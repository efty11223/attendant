// lib/screens/cr/enroll_students_screen.dart
import 'package:flutter/material.dart';
import 'package:attendant/models/section.dart';
import 'package:attendant/models/student.dart';
import 'package:attendant/services/database_helper.dart';

class EnrollStudentsScreen extends StatefulWidget {
  static const routeName = '/enroll-students';

  const EnrollStudentsScreen({super.key});

  @override
  State<EnrollStudentsScreen> createState() => _EnrollStudentsScreenState();
}

class _EnrollStudentsScreenState extends State<EnrollStudentsScreen> {
  final db = DatabaseHelper.instance;

  final List<String> _classTypes = ['Theory', 'Lab'];
  String? _selectedClassType;

  final _sectionNameController = TextEditingController();
  final _semesterController = TextEditingController();
  final List<TextEditingController> _studentNameControllers = [];
  final List<TextEditingController> _studentIdControllers = [];
  final _formKey = GlobalKey<FormState>();
  bool _isLoading = false;
  List<Section> _sections = [];
  Section? _selectedSection;

  @override
  void initState() {
    super.initState();
    _fetchSections();
    _addStudentRow();
    _selectedClassType = _classTypes.first;
  }

  @override
  void dispose() {
    _sectionNameController.dispose();
    _semesterController.dispose();
    for (var controller in _studentNameControllers) {
      controller.dispose();
    }
    for (var controller in _studentIdControllers) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _fetchSections() async {
    setState(() {
      _isLoading = true;
    });
    final sectionsData = await db.getSections();
    setState(() {
      _sections = sectionsData;
      _isLoading = false;
      if (_selectedSection != null &&
          !_sections.any((s) => s.id == _selectedSection!.id)) {
        _selectedSection = null;
      }
    });
  }

  void _addStudentRow() {
    setState(() {
      _studentNameControllers.add(TextEditingController());
      _studentIdControllers.add(TextEditingController());
    });
  }

  void _removeStudentRow(int index) {
    setState(() {
      _studentNameControllers[index].dispose();
      _studentIdControllers[index].dispose();
      _studentNameControllers.removeAt(index);
      _studentIdControllers.removeAt(index);
    });
  }

  // 🎯 NEW: Section Deletion Logic
  Future<void> _deleteSection(Section section) async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(
          'Confirm Deletion',
          style: TextStyle(color: Color.fromARGB(255, 237, 65, 53)),
        ),
        content: Text(
          'Are you sure you want to permanently delete section "${section.name} - ${section.semester}"?\n\nThis will delete **ALL** related student enrollments and attendance records for this section.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text(
              'Delete Permanently',
              style: TextStyle(color: Colors.red),
            ),
          ),
        ],
      ),
    );

    if (confirmed == true && section.id != null) {
      setState(() => _isLoading = true);
      try {
        await db.deleteSection(section.id!);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Section "${section.name}" and all associated data deleted.',
              ),
            ),
          );
        }
        // Reset and refresh the list
        setState(() {
          _selectedSection = null;
        });
        await _fetchSections();
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text('Error deleting section: $e')));
        }
      } finally {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _saveSectionAndStudents() async {
    if (!_formKey.currentState!.validate() || _selectedClassType == null) {
      return;
    }
    setState(() {
      _isLoading = true;
    });

    int? sectionId;
    final bool isNewSection = _selectedSection == null; // Determine mode

    // 1. Handle Section Creation/Selection
    if (isNewSection) {
      // Create NEW section
      final newSection = Section(
        name: _sectionNameController.text.trim(),
        semester: _semesterController.text.trim(),
      );
      sectionId = await db.insertSection(newSection);

      if (sectionId == 0) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Error: A section with this name and semester already exists.',
              ),
            ),
          );
        }
        setState(() => _isLoading = false);
        return;
      }
    } else {
      // Use EXISTING section ID
      sectionId = _selectedSection!.id;
    }

    // 2. Prepare Student List
    final List<Student> students = [];
    for (int i = 0; i < _studentNameControllers.length; i++) {
      final studentName = _studentNameControllers[i].text.trim();
      final studentId = _studentIdControllers[i].text.trim();

      // Only add students where both fields are filled
      if (studentName.isNotEmpty && studentId.isNotEmpty) {
        students.add(Student(id: studentId, name: studentName));
      }
    }

    if (students.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Please add at least one student.')),
        );
      }
      setState(() => _isLoading = false);
      return;
    }

    // 3. Perform Enrollment using the CORRECT Database Function 🛠️
    try {
      if (isNewSection) {
        // 🟢 NEW SECTION: Use OVERWRITE (to set the initial roster)
        await db.bulkInsertEnrollments_Overwrite(students, sectionId!, [
          _selectedClassType!,
        ]);
      } else {
        // ✅ EXISTING SECTION: Use ADD (to preserve existing students)
        await db.addStudentsToEnrollments(students, sectionId!, [
          _selectedClassType!,
        ]);
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '${students.length} students enrolled in ${(_selectedSection?.name ?? _sectionNameController.text)} - $_selectedClassType!',
            ),
          ),
        );
      }

      // Reset UI state
      _sectionNameController.clear();
      _semesterController.clear();
      _studentNameControllers.first.clear();
      _studentIdControllers.first.clear();

      setState(() {
        _selectedSection = null;
        // Keep only one row visible after saving
        while (_studentNameControllers.length > 1) {
          _removeStudentRow(_studentNameControllers.length - 1);
        }
      });
      _fetchSections();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error saving students and enrollment: $e')),
        );
      }
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Enroll Students')),
      body: _buildEnrollNewTab(),
    );
  }

  Widget _buildEnrollNewTab() {
    bool isCreatingNewSection = _selectedSection == null;

    final List<Section> sectionsWithNewOption = [
      Section(id: null, name: 'Create New Section', semester: ''),
      ..._sections,
    ];
    final selectedValue = _selectedSection ?? sectionsWithNewOption.first;

    return _isLoading && _sections.isEmpty && _selectedSection == null
        ? const Center(child: CircularProgressIndicator())
        : Padding(
            padding: const EdgeInsets.all(16.0),
            child: Form(
              key: _formKey,
              child: ListView(
                children: [
                  // --- 1. Select/Create Section ---
                  DropdownButtonFormField<Section>(
                    value: selectedValue,
                    decoration: const InputDecoration(
                      labelText: 'Select Section or Create New',
                      border: OutlineInputBorder(),
                    ),
                    items: sectionsWithNewOption.map((Section section) {
                      return DropdownMenuItem<Section>(
                        value: section,
                        child: Text(
                          section.id == null
                              ? section.name
                              : '${section.name} - ${section.semester}',
                        ),
                      );
                    }).toList(),
                    onChanged: (Section? newValue) {
                      setState(() {
                        _selectedSection = newValue?.id == null
                            ? null
                            : newValue;
                        if (_selectedSection != null) {
                          _sectionNameController.clear();
                          _semesterController.clear();
                        }
                      });
                    },
                  ),
                  const SizedBox(height: 16),

                  // 🎯 NEW: DELETE BUTTON (Visible only when an existing section is selected)
                  if (_selectedSection != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 16.0),
                      child: OutlinedButton.icon(
                        icon: const Icon(
                          Icons.delete_forever,
                          color: Colors.red,
                        ),
                        label: const Text(
                          'Delete Selected Section',
                          style: TextStyle(color: Colors.red),
                        ),
                        onPressed: _isLoading
                            ? null
                            : () => _deleteSection(_selectedSection!),
                        style: OutlinedButton.styleFrom(
                          side: const BorderSide(color: Colors.red),
                          padding: const EdgeInsets.symmetric(vertical: 15),
                        ),
                      ),
                    ),

                  TextFormField(
                    controller: _sectionNameController,
                    decoration: InputDecoration(
                      labelText: 'New Section Name',
                      border: const OutlineInputBorder(),
                      enabled: isCreatingNewSection,
                    ),
                    validator: (value) {
                      if (isCreatingNewSection &&
                          (value == null || value.trim().isEmpty)) {
                        return 'Please enter a section name.';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _semesterController,
                    decoration: InputDecoration(
                      labelText: 'Semester (e.g., Fall 2024)',
                      border: const OutlineInputBorder(),
                      enabled: isCreatingNewSection,
                    ),
                    validator: (value) {
                      if (isCreatingNewSection &&
                          (value == null || value.trim().isEmpty)) {
                        return 'Please enter a semester.';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 24),

                  // --- 2. Select Class Type ---
                  DropdownButtonFormField<String>(
                    value: _selectedClassType,
                    decoration: const InputDecoration(
                      labelText: 'Select Class Type (Theory or Lab)',
                      border: OutlineInputBorder(),
                    ),
                    items: _classTypes.map((String type) {
                      return DropdownMenuItem<String>(
                        value: type,
                        child: Text(type),
                      );
                    }).toList(),
                    onChanged: (String? newValue) {
                      setState(() {
                        _selectedClassType = newValue;
                      });
                    },
                    validator: (value) =>
                        value == null ? 'Please select a class type.' : null,
                  ),
                  const SizedBox(height: 24),

                  // --- 3. Student List ---
                  const Text(
                    'Student List:',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  ...List.generate(_studentNameControllers.length, (index) {
                    final isRowMandatory = index == 0;

                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8.0),
                      child: Row(
                        children: [
                          Expanded(
                            flex: 2,
                            child: TextFormField(
                              controller: _studentNameControllers[index],
                              decoration: InputDecoration(
                                labelText: 'Student Name ${index + 1}',
                                border: const OutlineInputBorder(),
                              ),
                              validator: (value) {
                                final name = value?.trim() ?? '';
                                final studentId = _studentIdControllers[index]
                                    .text
                                    .trim();
                                if (!isRowMandatory &&
                                    name.isEmpty &&
                                    studentId.isEmpty) {
                                  return null;
                                }
                                if (name.isEmpty) {
                                  return 'Enter a student name.';
                                }
                                if (!Student.hasValidName(name)) {
                                  return 'Enter a name, not a numeric ID.';
                                }
                                return null;
                              },
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            flex: 1,
                            child: TextFormField(
                              controller: _studentIdControllers[index],
                              keyboardType: TextInputType.number,
                              decoration: InputDecoration(
                                labelText: 'Student ID ${index + 1}',
                                border: const OutlineInputBorder(),
                                helperText: 'Digits only',
                              ),
                              validator: (value) {
                                final studentId = value?.trim() ?? '';
                                final name = _studentNameControllers[index].text
                                    .trim();
                                if (!isRowMandatory &&
                                    studentId.isEmpty &&
                                    name.isEmpty) {
                                  return null;
                                }
                                if (studentId.isEmpty) {
                                  return 'Enter a student ID.';
                                }
                                if (!Student.hasValidId(studentId)) {
                                  return 'Student ID must contain digits only.';
                                }
                                return null;
                              },
                            ),
                          ),
                          // Only allow removal if there is more than one row
                          if (_studentNameControllers.length > 1)
                            IconButton(
                              icon: const Icon(
                                Icons.remove_circle,
                                color: Colors.red,
                              ),
                              onPressed: () => _removeStudentRow(index),
                            ),
                          // Placeholder for alignment
                          if (_studentNameControllers.length == 1)
                            const SizedBox(width: 48),
                        ],
                      ),
                    );
                  }),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: _addStudentRow,
                      icon: const Icon(Icons.add),
                      label: const Text('Add Student'),
                    ),
                  ),
                  const SizedBox(height: 24),
                  _isLoading
                      ? const Center(child: CircularProgressIndicator())
                      : ElevatedButton(
                          onPressed: _saveSectionAndStudents,
                          style: ElevatedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 15),
                            textStyle: const TextStyle(fontSize: 18),
                          ),
                          child: Text(
                            _selectedSection != null
                                ? 'Add Students to Section'
                                : 'Create Section & Enroll',
                          ),
                        ),
                ],
              ),
            ),
          );
  }
}
