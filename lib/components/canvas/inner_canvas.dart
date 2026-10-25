import 'package:defer_pointer/defer_pointer.dart';
import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:saber/components/canvas/_canvas_background_painter.dart';
import 'package:saber/components/canvas/_canvas_painter.dart';
import 'package:saber/components/canvas/_stroke.dart';
import 'package:saber/components/canvas/canvas_image.dart';
import 'package:saber/components/canvas/image/editor_image.dart';
import 'package:saber/components/canvas/quill/audio_embed.dart';
import 'package:saber/components/canvas/quill/tab_embed.dart';
import 'package:saber/data/editor/editor_core_info.dart';
import 'package:saber/data/editor/saber_quill_controller.dart';
import 'package:saber/data/prefs.dart';
import 'package:saber/data/tools/select.dart';
import 'package:saber/data/tools/shape_fitting.dart';
import 'package:saber/i18n/strings.g.dart';
import 'package:sbn/canvas_background_pattern.dart';
import 'package:sbn/quill_styles.dart';

class InnerCanvas extends StatefulWidget {
  const new({
    super.key,
    required this.pageIndex,
    this.redrawPageListenable,
    required this.width,
    required this.height,
    this.showPageIndicator = true,
    this.textEditing = false,
    required this.coreInfo,
    required this.currentStroke,
    required this.currentStrokeDetectedShape,
    required this.currentSelection,
    this.setAsBackground,
    this.onTypeAt,
    this.onRenderObjectChange,
    required this.currentToolIsSelect,
    required this.currentScale,
  });

  final int pageIndex;
  final Listenable? redrawPageListenable;
  final double width;
  final double height;
  final bool showPageIndicator;
  final bool textEditing;
  final EditorCoreInfo coreInfo;
  final Stroke? currentStroke;
  final FittedShape? currentStrokeDetectedShape;
  final SelectResult? currentSelection;
  final void Function(EditorImage image)? setAsBackground;

  /// Called when the user taps the page with the text tool, with the row
  /// and column of the grid cell they tapped.
  final void Function(int pageIndex, int row)? onTypeAt;

  final ValueChanged<RenderObject>? onRenderObjectChange;

  final bool currentToolIsSelect;

  final double currentScale;

  static const defaultBackgroundColor = Color(0xFFFCFCFC);

  /// How far typed text is inset from the edges of the page, so that it
  /// lines up with the background pattern instead of running into it.
  ///
  /// The grid's vertical lines and the dots are one [lineHeight] apart, so
  /// insetting by a full line height leaves exactly one cell free. The
  /// college patterns draw their margin line at twice the line height, so
  /// text starts just past it, on the side the pattern leaves free.
  @visibleForTesting
  static EdgeInsets quillPadding(
    CanvasBackgroundPattern pattern,
    int lineHeight,
  ) {
    const defaultInset = 0.5;
    const pastMarginLine = 2.25;
    final (double left, double right) = switch (pattern) {
      .grid || .dots => (1, defaultInset),
      .collegeLtr => (pastMarginLine, defaultInset),
      .collegeRtl => (defaultInset, pastMarginLine),
      _ => (defaultInset, defaultInset),
    };
    return EdgeInsets.only(
      top: lineHeight * 1.2,
      left: lineHeight * left,
      right: lineHeight * right,
      bottom: lineHeight * 0.5,
    );
  }

  @override
  State<InnerCanvas> createState() => _InnerCanvasState();
}

class _InnerCanvasState extends State<InnerCanvas> {
  /// Prefs that affect how this canvas is painted,
  /// so changing them in the settings takes effect immediately.
  late final List<Listenable> _appearanceStows = [
    stows.canvasTextFont,
    stows.backgroundPatternColor,
    stows.backgroundPatternSecondaryColor,
    stows.backgroundPatternOpacity,
    stows.backgroundPatternFillTopMargin,
  ];

  @override
  void initState() {
    for (final stow in _appearanceStows) {
      stow.addListener(_onAppearanceChanged);
    }
    super.initState();
  }

  @override
  void dispose() {
    for (final stow in _appearanceStows) {
      stow.removeListener(_onAppearanceChanged);
    }
    super.dispose();
  }

  void _onAppearanceChanged() {
    if (mounted) setState(() {});
  }

  /// How far it is from the top of a line of writing down to the
  /// baseline the letters stand on.
  ///
  /// This is the room an embed has to take up without making the line
  /// taller than one cell of the grid, which would put every line
  /// below it out of step with the pattern.
  static double _roomAboveTheBaseline(TextStyle paragraphStyle) {
    final painter = TextPainter(
      text: TextSpan(text: 'x', style: paragraphStyle),
      textDirection: TextDirection.ltr,
    )..layout();
    return painter.computeLineMetrics().first.ascent;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final brightness = theme.brightness;
    final invert = stows.editorAutoInvert.value && brightness == .dark;
    final Color backgroundColor =
        widget.coreInfo.backgroundColor ?? InnerCanvas.defaultBackgroundColor;

    if (widget.coreInfo.pages.isEmpty) {
      return SizedBox(width: widget.width, height: widget.height);
    }

    final page = widget.coreInfo.pages[widget.pageIndex];
    // A page can carry a pattern of its own; otherwise it follows the
    // rest of the document.
    final backgroundPattern =
        page.backgroundPattern ?? widget.coreInfo.backgroundPattern;

    final font = stows.canvasTextFont.value;
    final paragraphStyle = TextStyle(
      fontFamily: font.fontFamily,
      fontFamilyFallback: font.fontFamilyFallback,
      // Matches the paragraph style in SaberQuillStyles.
      fontSize: widget.coreInfo.lineHeight * 0.7,
      height: 1 / 0.7,
    );
    final padding = InnerCanvas.quillPadding(
      backgroundPattern,
      widget.coreInfo.lineHeight,
    );

    // Tell the controller how wide the page is, so that a line which
    // wraps by itself can be set against the blank rows below it.
    final controller = page.quill.controller;
    if (controller is SaberQuillController) {
      final textWidth = widget.width - padding.horizontal;
      controller.measureWrappedRows = (paragraph) {
        final painter = TextPainter(
          text: TextSpan(
            text: paragraph.isEmpty ? ' ' : paragraph,
            style: paragraphStyle,
          ),
          textDirection: TextDirection.ltr,
        )..layout(maxWidth: textWidth);
        return painter.computeLineMetrics().length;
      };
    }

    final quillEditor = widget.coreInfo.pages.isNotEmpty
        ? QuillEditor(
            controller:
                widget.coreInfo.pages[widget.pageIndex].quill.controller,
            config: QuillEditorConfig(
              customStyles: SaberQuillStyles.get(
                invert: invert,
                secondary: colorScheme.secondary,
                lineHeight: widget.coreInfo.lineHeight,
                font: stows.canvasTextFont.value,
              ),
              scrollable: false,
              autoFocus: false,
              expands: true,
              placeholder: widget.textEditing
                  ? t.editor.quill.typeSomething
                  : null,
              showCursor: true,
              embedBuilders: [
                TabEmbedBuilder(lineHeight: widget.coreInfo.lineHeight),
                AudioEmbedBuilder(
                  lineHeight: widget.coreInfo.lineHeight,
                  gridOffset: AudioEmbedBuilder.gridOffsetInLine(
                    paddingAboveTheFirstLine: padding.top,
                    lineHeight: widget.coreInfo.lineHeight,
                  ),
                  roomAboveTheBaseline: _roomAboveTheBaseline(paragraphStyle),
                ),
              ],
              // Tab puts a gap in the line that reaches the next cell
              // of the grid, rather than indenting the whole line or
              // typing a space. See TabEmbed.
              //
              // Taken here rather than through customShortcuts: the
              // editor's own key handling sits inside those and eats
              // tab before they are reached.
              // ignore: experimental_member_use
              onKeyPressed: (event, node) => handleTabKey(
                event,
                widget.coreInfo.pages[widget.pageIndex].quill.controller,
              ),
              keyboardAppearance: invert ? .dark : .light,
              padding: padding,
              showCodeBlockLineNumbers: false,
            ),
            scrollController: ScrollController(),
            focusNode: widget.coreInfo.pages[widget.pageIndex].quill.focusNode,
          )
        : null;

    return RepaintBoundary(
      child: CustomPaint(
        painter: CanvasBackgroundPainter(
          invert: invert,
          backgroundColor: () {
            if (page.backgroundImage != null) {
              return Colors.white;
            } else {
              return backgroundColor;
            }
          }(),
          backgroundPattern: () {
            if (page.backgroundImage != null) {
              return CanvasBackgroundPattern.none;
            } else {
              return backgroundPattern;
            }
          }(),
          lineHeight: widget.coreInfo.lineHeight,
          lineThickness: widget.coreInfo.lineThickness,
          primaryColor:
              stows.backgroundPatternColor.value ??
              CanvasBackgroundPainter.defaultPrimaryColor,
          secondaryColor:
              stows.backgroundPatternSecondaryColor.value ??
              CanvasBackgroundPainter.defaultSecondaryColor,
          patternOpacity: stows.backgroundPatternOpacity.value / 100,
          fillTopMargin: stows.backgroundPatternFillTopMargin.value,
        ),
        foregroundPainter: CanvasPainter(
          repaint: widget.redrawPageListenable,
          invert: invert,
          strokes: page.strokes,
          laserStrokes: page.laserStrokes,
          currentStroke: widget.currentStroke,
          currentSelection: widget.currentSelection,
          primaryColor: colorScheme.primary,
          page: page,
          showPageIndicator: widget.showPageIndicator,
          pageIndex: widget.pageIndex,
          totalPages: widget.coreInfo.pages.length,
          currentScale: widget.currentScale,
          defaultTextStyle: theme.textTheme.bodyMedium!,
        ),
        isComplex: true,
        willChange: true,
        child: SizedBox(
          width: widget.width,
          height: widget.height,
          child: DeferredPointerHandler(
            child: Stack(
              children: [
                if (page.backgroundImage != null)
                  CanvasImage(
                    filePath: widget.coreInfo.filePath,
                    image: page.backgroundImage!,
                    pageSize: Size(widget.width, widget.height),
                    setAsBackground: null,
                    isBackground: true,
                    readOnly: true,
                  ),
                Positioned(
                  top: 0,
                  left: 0,
                  width: widget.width,
                  height: widget.height,
                  // Listener rather than GestureDetector: the tap still
                  // reaches the editor, which places the caret itself
                  // whenever the spot already exists.
                  child: Listener(
                    onPointerUp: widget.textEditing && !widget.coreInfo.readOnly
                        ? (event) {
                            final inset = InnerCanvas.quillPadding(
                              backgroundPattern,
                              widget.coreInfo.lineHeight,
                            );
                            final local =
                                (context.findRenderObject() as RenderBox?)
                                    ?.globalToLocal(event.position);
                            if (local == null) return;
                            widget.onTypeAt?.call(
                              widget.pageIndex,
                              ((local.dy - inset.top) /
                                      widget.coreInfo.lineHeight)
                                  .floor(),
                            );
                          }
                        : null,
                    child: IgnorePointer(
                      ignoring: widget.coreInfo.readOnly || !widget.textEditing,
                      child: quillEditor,
                    ),
                  ),
                ),
                for (int i = 0; i < page.images.length; i++)
                  CanvasImage(
                    filePath: widget.coreInfo.filePath,
                    image: page.images[i],
                    pageSize: Size(widget.width, widget.height),
                    setAsBackground: widget.setAsBackground,
                    readOnly:
                        widget.coreInfo.readOnly || !widget.currentToolIsSelect,
                    selected:
                        widget.currentSelection?.images.contains(
                          page.images[i],
                        ) ??
                        false,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
