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
  // 🎯 FIX 1: Use the DatabaseHelper Singleton instance once as a class field
  final db = DatabaseHelper.instance;

  // Use a class type list for the dropdown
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
    // Set a default value for class type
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
    // 🎯 FIX 2: Use the class field 'db'
    final sectionsData = await db.getSections();
    setState(() {
      _sections = sectionsData;
      _isLoading = false;
      // If a section was previously selected and is still in the list, keep it.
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

  // NEW/UPDATED LOGIC: Handles both section creation and student enrollment
  Future<void> _saveSectionAndStudents() async {
    // We use validate on the main fields (Section/Class Type)
    if (!_formKey.currentState!.validate() || _selectedClassType == null) {
      return;
    }
    setState(() {
      _isLoading = true;
    });

    int? sectionId;

    if (_selectedSection == null) {
      // 1. Create new section
      final newSection = Section(
        name: _sectionNameController.text.trim(),
        semester: _semesterController.text.trim(),
      );
      sectionId = await db.insertSection(newSection); // Use 'db'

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
      // 1. Use existing section
      sectionId = _selectedSection!.id;
    }

    // 2. Prepare student data
    final List<Student> students = [];
    for (int i = 0; i < _studentNameControllers.length; i++) {
      final studentName = _studentNameControllers[i].text.trim();
      final studentId = _studentIdControllers[i].text.trim();

      if (studentName.isNotEmpty && studentId.isNotEmpty) {
        // Note: The sectionId on the Student model is ignored by the DB now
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

    try {
      // 3. Insert Students (base record) and Enrollments
      // 🎯 FIX: Changed to bulkInsertEnrollments and passed [_selectedClassType!]
      // to match the updated, robust function signature in DatabaseHelper.
      await db.bulkInsertEnrollments(
        students,
        sectionId!,
        [_selectedClassType!], // Pass as a single-item List
      );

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
        // Clean up extra rows while keeping the first one.
        while (_studentNameControllers.length > 1) {
          _removeStudentRow(_studentNameControllers.length - 1);
        }
      });
      _fetchSections(); // Refresh the section list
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
    // 🎯 FIX 4: Removed unnecessary DefaultTabController wrapper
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
                                if (isRowMandatory &&
                                    (value == null || value.trim().isEmpty)) {
                                  return 'Required';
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
                              decoration: InputDecoration(
                                labelText: 'Student ID ${index + 1}',
                                border: const OutlineInputBorder(),
                              ),
                              validator: (value) {
                                if (isRowMandatory &&
                                    (value == null || value.trim().isEmpty)) {
                                  return 'Required';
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
                          child: const Text('Save Enrollment'),
                        ),
                ],
              ),
            ),
          );
  }
}
