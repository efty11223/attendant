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
  final _sectionNameController = TextEditingController();
  final _semesterController = TextEditingController();
  final List<TextEditingController> _studentNameControllers = [];
  final List<TextEditingController> _studentIdControllers = [];
  final _formKey = GlobalKey<FormState>();
  bool _isLoading = false;
  List<Section> _sections = [];
  List<Student> _studentsInSelectedSection = [];
  Section? _selectedSection;

  @override
  void initState() {
    super.initState();
    _fetchSections();
    _addStudentRow();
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
      // Corrected: Don't automatically select the first section here.
      // The `_selectedSection` remains null by default.
      _selectedSection = null;
    });
  }

  Future<void> _fetchStudentsInSelectedSection() async {
    if (_selectedSection == null) return;
    setState(() {
      _isLoading = true;
    });
    final dbHelper = DatabaseHelper();
    final studentsData = await dbHelper.getStudentsBySection(
      _selectedSection!.id!,
    );
    setState(() {
      _studentsInSelectedSection = studentsData;
      _isLoading = false;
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

  Future<void> _saveSectionAndStudents() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }
    setState(() {
      _isLoading = true;
    });

    final dbHelper = DatabaseHelper();
    int? sectionId;

    if (_selectedSection == null) {
      // Create new section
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
        setState(() {
          _isLoading = false;
        });
        return;
      }
    } else {
      // Use existing section
      sectionId = _selectedSection!.id;
    }

    if (sectionId == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Error: Could not determine section ID.'),
          ),
        );
      }
      setState(() {
        _isLoading = false;
      });
      return;
    }

    final List<Student> students = [];
    for (int i = 0; i < _studentNameControllers.length; i++) {
      final studentName = _studentNameControllers[i].text.trim();
      final studentId = _studentIdControllers[i].text.trim();

      if (studentName.isNotEmpty && studentId.isNotEmpty) {
        students.add(
          Student(id: studentId, name: studentName, sectionId: sectionId),
        );
      }
    }

    if (students.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Please add at least one student.')),
        );
      }
      setState(() {
        _isLoading = false;
      });
      return;
    }

    try {
      await dbHelper.insertStudents(students);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '${students.length} students added to ${(_selectedSection?.name ?? _sectionNameController.text)}!',
            ),
          ),
        );
      }

      // Corrected: Reset the state to allow creating a new section or adding to an existing one
      _sectionNameController.clear();
      _semesterController.clear();
      _studentNameControllers.forEach((c) => c.clear());
      _studentIdControllers.forEach((c) => c.clear());

      setState(() {
        _selectedSection = null; // Corrected: Set selected section back to null
        _studentNameControllers.removeRange(1, _studentNameControllers.length);
        _studentIdControllers.removeRange(1, _studentIdControllers.length);
      });
      _fetchSections();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Error saving students: $e')));
      }
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  Future<void> _showEditStudentDialog(Student student) async {
    final nameController = TextEditingController(text: student.name);
    final idController = TextEditingController(text: student.id);
    final formKey = GlobalKey<FormState>();

    final result = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Edit Student'),
          content: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: nameController,
                  decoration: const InputDecoration(labelText: 'Name'),
                  validator: (value) =>
                      value!.isEmpty ? 'Name cannot be empty' : null,
                ),
                TextFormField(
                  controller: idController,
                  decoration: const InputDecoration(labelText: 'ID'),
                  validator: (value) =>
                      value!.isEmpty ? 'ID cannot be empty' : null,
                  enabled: false, // Prevent editing of the ID (primary key)
                ),
              ],
            ),
          ),
          actions: <Widget>[
            TextButton(
              child: const Text('Cancel'),
              onPressed: () {
                Navigator.of(context).pop(false);
              },
            ),
            ElevatedButton(
              child: const Text('Save'),
              onPressed: () async {
                if (formKey.currentState!.validate()) {
                  final dbHelper = DatabaseHelper();
                  final updatedStudent = Student(
                    id: student.id,
                    name: nameController.text.trim(),
                    sectionId: student.sectionId,
                  );
                  await dbHelper.updateStudent(updatedStudent);
                  if (mounted) Navigator.of(context).pop(true);
                }
              },
            ),
          ],
        );
      },
    );

    if (result == true) {
      _fetchStudentsInSelectedSection();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Student updated successfully!')),
        );
      }
    }
  }

  Future<void> _showDeleteStudentDialog(Student student) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Delete Student?'),
          content: Text('Are you sure you want to delete ${student.name}?'),
          actions: <Widget>[
            TextButton(
              child: const Text('Cancel'),
              onPressed: () => Navigator.of(context).pop(false),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
              child: const Text('Delete'),
              onPressed: () async {
                final dbHelper = DatabaseHelper();
                await dbHelper.deleteStudent(student.id);
                if (mounted) Navigator.of(context).pop(true);
              },
            ),
          ],
        );
      },
    );

    if (result == true) {
      _fetchStudentsInSelectedSection();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Student deleted successfully!')),
        );
      }
    }
  }

  Future<void> _showDeleteSectionDialog() async {
    if (_selectedSection == null) return;
    final result = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Delete Section?'),
          content: Text(
            'Are you sure you want to delete section "${_selectedSection!.name} - ${_selectedSection!.semester}"? All associated students and attendance records will also be deleted.',
          ),
          actions: <Widget>[
            TextButton(
              child: const Text('Cancel'),
              onPressed: () => Navigator.of(context).pop(false),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
              child: const Text('Delete'),
              onPressed: () async {
                final dbHelper = DatabaseHelper();
                await dbHelper.deleteSection(_selectedSection!.id!);
                if (mounted) Navigator.of(context).pop(true);
              },
            ),
          ],
        );
      },
    );
    if (result == true) {
      _fetchSections();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Section deleted successfully!')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Manage Sections & Students'),
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Enroll New Students'),
              Tab(text: 'Edit Existing Students'),
            ],
          ),
        ),
        body: TabBarView(
          children: [_buildEnrollNewTab(), _buildEditExistingTab()],
        ),
      ),
    );
  }

  Widget _buildEnrollNewTab() {
    bool isCreatingNewSection = _selectedSection == null;

    final List<Section> sectionsWithNewOption = [
      Section(id: null, name: 'Create New Section', semester: ''),
      ..._sections,
    ];
    final selectedValue = _selectedSection ?? sectionsWithNewOption.first;

    return _isLoading && _sections.isEmpty
        ? const Center(child: CircularProgressIndicator())
        : Padding(
            padding: const EdgeInsets.all(16.0),
            child: Form(
              key: _formKey,
              child: ListView(
                children: [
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
                          child: const Text('Save Section & Students'),
                        ),
                ],
              ),
            ),
          );
  }

  Widget _buildEditExistingTab() {
    return _isLoading
        ? const Center(child: CircularProgressIndicator())
        : Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<Section>(
                        value: _selectedSection,
                        decoration: const InputDecoration(
                          labelText: 'Select Section to Edit',
                          border: OutlineInputBorder(),
                        ),
                        items: _sections.map((Section section) {
                          return DropdownMenuItem<Section>(
                            value: section,
                            child: Text(
                              '${section.name} - ${section.semester}',
                            ),
                          );
                        }).toList(),
                        onChanged: (Section? newValue) {
                          setState(() {
                            _selectedSection = newValue;
                          });
                          _fetchStudentsInSelectedSection();
                        },
                        validator: (value) =>
                            value == null ? 'Please select a section.' : null,
                      ),
                    ),
                    const SizedBox(width: 8),
                    if (_selectedSection != null)
                      IconButton(
                        icon: const Icon(Icons.delete, color: Colors.red),
                        onPressed: _showDeleteSectionDialog,
                        tooltip: 'Delete selected section',
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                const Text(
                  'Students in Section:',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                Expanded(
                  child: ListView.builder(
                    itemCount: _studentsInSelectedSection.length,
                    itemBuilder: (context, index) {
                      final student = _studentsInSelectedSection[index];
                      return Card(
                        child: ListTile(
                          title: Text(student.name),
                          subtitle: Text('ID: ${student.id}'),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                icon: const Icon(
                                  Icons.edit,
                                  color: Colors.blue,
                                ),
                                onPressed: () =>
                                    _showEditStudentDialog(student),
                              ),
                              IconButton(
                                icon: const Icon(
                                  Icons.delete,
                                  color: Colors.red,
                                ),
                                onPressed: () =>
                                    _showDeleteStudentDialog(student),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          );
  }
}
