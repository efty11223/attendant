class StudentRecordStatus {
  final int enrollmentCount;
  final int attendanceCount;

  const StudentRecordStatus({
    required this.enrollmentCount,
    required this.attendanceCount,
  });

  bool get canDelete => enrollmentCount == 0 && attendanceCount == 0;
}
