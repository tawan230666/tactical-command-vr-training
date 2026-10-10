/// Basic squad roles from the Territorial Defense Command student manual,
/// year 3, section "หน้าที่ของทหารภายในหมู่". These are role types,
/// not a complete establishment for every military/police unit.
/// https://www.tdc.mi.th/pdf/kts/Manual_Military_Student_3.pdf
const squadTrainingPositions = <String>[
  'ผู้บังคับหมู่',
  'หัวหน้าชุดยิง',
  'พลยิงอาวุธกล',
  'พลยิงเครื่องยิงลูกระเบิด',
  'พลปืนเล็ก',
];

/// Preserve the existing exercise-specific choices and saved custom values.
List<String> trainingPositions(String current) => <String>{
  'หัวหน้าชุด',
  'แนวหน้า',
  'สนับสนุน',
  'ระวังหลัง',
  ...squadTrainingPositions,
  if (current.trim().isNotEmpty) current,
}.toList();
