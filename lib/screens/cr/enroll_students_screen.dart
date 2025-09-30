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
    final dbHelper = DatabaseHelper();
    final sectionsData = await dbHelper.getSections();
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
    if (!_formKey.currentState!.validate() || _selectedClassType == null) {
      return;
    }
    setState(() {
      _isLoading = true;
    });

    final dbHelper = DatabaseHelper();
    int? sectionId;

    if (_selectedSection == null) {
      // 1. Create new section
      final newSection = Section(
        name: _sectionNameController.text.trim(),
        semester: _semesterController.text.trim(),
      );
      sectionId = await dbHelper.insertSection(newSection);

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
      // If we created a new section but added no students, you may want to delete the section,
      // but we'll keep it simple for now and rely on the delete button.
      setState(() => _isLoading = false);
      return;
    }

    try {
      // 3. Insert Students (base record, ignoring sectionId) and Enrollments
      // We use the new combined method
      await dbHelper.insertEnrollments(
        students,
        sectionId!,
        _selectedClassType!,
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
      _studentNameControllers.forEach((c) => c.clear());
      _studentIdControllers.forEach((c) => c.clear());

      setState(() {
        _selectedSection = null;
        _studentNameControllers.removeRange(1, _studentNameControllers.length);
        _studentIdControllers.removeRange(1, _studentIdControllers.length);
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

  // NOTE: The Edit Existing Students tab still relies on the old Student model with sectionId.
  // This part needs a full refactor to handle the many-to-many relationship,
  // but for now, we will comment out the functionality that breaks.

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 1, // Reduced to 1 tab for enrollment only
      child: Scaffold(
        appBar: AppBar(title: const Text('Enroll Students')),
        body: _buildEnrollNewTab(),
      ),
    );
  }

  Widget _buildEnrollNewTab() {
    // ... (Your existing buildEnrollNewTab logic, with the class type dropdown added)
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
                      if (isCreatingNewSection && value!.isEmpty) {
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
                      if (isCreatingNewSection && value!.isEmpty) {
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
                              validator: (value) =>
                                  value!.isEmpty ? 'Required' : null,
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
                              validator: (value) =>
                                  value!.isEmpty ? 'Required' : null,
                            ),
                          ),
                          IconButton(
                            icon: const Icon(
                              Icons.remove_circle,
                              color: Colors.red,
                            ),
                            onPressed: () => _removeStudentRow(index),
                          ),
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
