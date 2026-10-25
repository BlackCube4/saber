/// Rebuilds a document's delta with maps Quill is able to read.
///
/// What comes back out of a `.sbn2` file is keyed by dynamic rather
/// than by String, and `Document.fromJson` refuses that outright:
/// `_Map<dynamic, dynamic> is not a subtype of Map<String, dynamic>`.
/// The rebuild reaches all the way down, so that an embed's own
/// contents — a table's rows, say — are typed and can be changed
/// where they lie rather than only read.
List<dynamic> quillReadable(List<dynamic> delta) => <dynamic>[
  for (final op in delta) _readable(op),
];

Object? _readable(Object? value) => switch (value) {
  final Map<dynamic, dynamic> map => <String, dynamic>{
    for (final entry in map.entries) '${entry.key}': _readable(entry.value),
  },
  final List<dynamic> list => <dynamic>[
    for (final item in list) _readable(item),
  ],
  _ => value,
};
