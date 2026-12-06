import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import '../services/auth_service.dart';

class LessonsScreen extends StatefulWidget {
  final AuthService authService;
  final int initialGradeId;
  final VoidCallback onUnauthorized;

  const LessonsScreen({
    super.key,
    required this.authService,
    this.initialGradeId = 1,
    required this.onUnauthorized,
  });

  @override
  State<LessonsScreen> createState() => _LessonsScreenState();
}

class _LessonsScreenState extends State<LessonsScreen> {
  final ScrollController _scrollController = ScrollController();

  List _lessons = [];
  int _selectedGradeId = 1;
  String? _selectedGradeTitle;
  int _total = 0;
  int _currentPage = 1;
  int? _lastPage;
  bool _hasMore = true;
  bool _isLoading = true;
  bool _isLoadingMore = false;
  bool _isGradesLoading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _selectedGradeId = widget.initialGradeId;
    _scrollController.addListener(_onScroll);
    _fetchLessons(_selectedGradeId, reset: true);
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    if (_isLoading || _isLoadingMore || !_hasMore || _error != null) return;

    final maxScroll = _scrollController.position.maxScrollExtent;
    final currentScroll = _scrollController.position.pixels;

    if (currentScroll >= maxScroll - 220) {
      _fetchLessons(_selectedGradeId, reset: false);
    }
  }

  Dio _buildDio() {
    final token = widget.authService.token;
    return Dio(
      BaseOptions(
        baseUrl: AuthService.baseUrl,
        connectTimeout: const Duration(seconds: 10),
        receiveTimeout: const Duration(seconds: 10),
        headers: {
          'Accept': 'application/json',
          if (token != null && token.isNotEmpty)
            'Authorization': 'Bearer $token',
        },
      ),
    );
  }

  String _extractWeekNumber(Map lesson) {
    final rawWeek = lesson['week'] ?? lesson['week_number'];
    if (rawWeek != null) {
      final text = rawWeek.toString().trim();
      if (text.isNotEmpty && text.toLowerCase() != 'null') {
        final match = RegExp(r'\d+').firstMatch(text);
        if (match != null) {
          return match.group(0)!;
        }
        return text;
      }
    }
    return '—';
  }

  String _formatWeekTitle(Map lesson) {
    final weekNum = _extractWeekNumber(lesson);
    if (weekNum == '—') return 'Hafta Belirtilmemiş';
    final parsedNum = int.tryParse(weekNum);
    if (parsedNum != null) {
      return '$parsedNum. Hafta';
    }
    return weekNum;
  }

  dynamic _extractRawStatus(Map lesson) {
    final candidates = [
      lesson['lesson_status'],
      lesson['lessonStatus'],
      lesson['status'],
      lesson['state'],
    ];

    for (final candidate in candidates) {
      if (candidate == null) continue;
      if (candidate is Map) {
        final inner = candidate['code'] ??
            candidate['slug'] ??
            candidate['key'] ??
            candidate['value'] ??
            candidate['name'] ??
            candidate['title'] ??
            candidate['id'];
        if (inner != null && inner.toString().trim().isNotEmpty) {
          return inner;
        }
      } else if (candidate.toString().trim().isNotEmpty) {
        return candidate;
      }
    }

    if (lesson['is_current'] == true || lesson['is_current'] == 1) {
      return 'current_week';
    }
    if (lesson['is_completed'] == true || lesson['is_completed'] == 1) {
      return 'taught';
    }

    return null;
  }

  String _normalizeStatusKey(Map lesson) {
    final rawStatus = _extractRawStatus(lesson);
    if (rawStatus == null) return 'not_taught';

    final normalized = rawStatus
        .toString()
        .trim()
        .toLowerCase()
        .replaceAll('ı', 'i')
        .replaceAll('İ', 'i')
        .replaceAll('ş', 's')
        .replaceAll('ğ', 'g')
        .replaceAll('ü', 'u')
        .replaceAll('ö', 'o')
        .replaceAll('ç', 'c')
        .replaceAll(RegExp(r'[\s_-]+'), '_');

    if (normalized == 'islendi' ||
        normalized == 'taught' ||
        normalized == 'completed' ||
        normalized == 'done' ||
        normalized == 'tamamlandi' ||
        normalized == 'islenmis' ||
        normalized.contains('islendi') ||
        normalized.contains('taught') ||
        normalized.contains('complet')) {
      return 'taught';
    }

    if (normalized == 'bu_haftanin_konusu' ||
        normalized == 'current_week' ||
        normalized == 'current' ||
        normalized == 'active' ||
        normalized == 'aktif' ||
        normalized == 'bu_hafta' ||
        normalized.contains('haftanin') ||
        normalized.contains('current')) {
      return 'current_week';
    }

    if (normalized == 'islenmedi' ||
        normalized == 'not_taught' ||
        normalized == 'pending' ||
        normalized == 'upcoming' ||
        normalized.contains('islenmedi') ||
        normalized.contains('not_taught')) {
      return 'not_taught';
    }

    if (normalized == '3') return 'taught';
    if (normalized == '2') return 'current_week';
    if (normalized == '1' || normalized == '0') return 'not_taught';

    return 'not_taught';
  }

  String _statusLabel(String statusKey) {
    switch (statusKey) {
      case 'taught':
        return 'İşlendi';
      case 'current_week':
        return 'Bu Haftanın Konusu';
      default:
        return 'İşlenmedi';
    }
  }

  Color _statusBackgroundColor(String statusKey) {
    switch (statusKey) {
      case 'taught':
        return const Color(0xFFE6F4EA);
      case 'current_week':
        return const Color(0xFFE8F0FE);
      default:
        return const Color(0xFFF1F3F4);
    }
  }

  Color _statusForegroundColor(String statusKey) {
    switch (statusKey) {
      case 'taught':
        return const Color(0xFF137333);
      case 'current_week':
        return const Color(0xFF1967D2);
      default:
        return const Color(0xFF5F6368);
    }
  }

  Color _statusBorderColor(String statusKey) {
    switch (statusKey) {
      case 'taught':
        return const Color(0xFF81C995);
      case 'current_week':
        return const Color(0xFF8AB4F8);
      default:
        return const Color(0xFFDADCE0);
    }
  }

  Future<List> _fetchGrades({String? search}) async {
    final dio = _buildDio();
    final query = <String, dynamic>{
      'per_page': 50,
      'sort_by': 'title',
      'sort_dir': 'asc',
      if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
    };

    final response = await dio.get('/grade', queryParameters: query);
    final body = response.data;
    final rawData = body is Map ? body['data'] : null;
    if (rawData is! List) return const [];

    return rawData
        .where((item) => item is Map)
        .map((item) => Map.of(item as Map))
        .toList();
  }

  Future<void> _openGradeLookup() async {
    if (_isGradesLoading) return;

    setState(() {
      _isGradesLoading = true;
      _error = null;
    });

    List initialGrades = const [];
    String? lookupError;

    try {
      initialGrades = await _fetchGrades();
    } on DioException catch (e) {
      if (e.response?.statusCode == 401 && mounted) {
        setState(() => _isGradesLoading = false);
        widget.onUnauthorized();
        return;
      }
      lookupError = e.message ?? 'Sınıf listesi alınamadı.';
    } catch (e) {
      lookupError = e.toString().replaceFirst('Exception: ', '');
    } finally {
      if (mounted) {
        setState(() => _isGradesLoading = false);
      }
    }

    if (!mounted) return;

    final selectedGrade = await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) {
        final searchController = TextEditingController();
        var items = initialGrades;
        var currentError = lookupError;
        var isSearching = false;

        return StatefulBuilder(
          builder: (context, setModalState) {
            Future<void> runSearch(String value) async {
              setModalState(() {
                isSearching = true;
                currentError = null;
              });
              try {
                final results = await _fetchGrades(search: value);
                setModalState(() => items = results);
              } on DioException catch (e) {
                setModalState(() => currentError = e.message ?? 'Arama hatası.');
              } catch (e) {
                setModalState(() {
                  currentError = e.toString().replaceFirst('Exception: ', '');
                });
              } finally {
                setModalState(() => isSearching = false);
              }
            }

            return Padding(
              padding: EdgeInsets.fromLTRB(
                16,
                4,
                16,
                16 + MediaQuery.of(context).viewInsets.bottom,
              ),
              child: SizedBox(
                height: MediaQuery.of(context).size.height * 0.65,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Sınıf Seç',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: searchController,
                      decoration: InputDecoration(
                        hintText: 'Sınıf ara...',
                        prefixIcon: const Icon(Icons.search),
                        suffixIcon: isSearching
                            ? const Padding(
                                padding: EdgeInsets.all(12),
                                child: SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                ),
                              )
                            : IconButton(
                                icon: const Icon(Icons.clear),
                                onPressed: () {
                                  searchController.clear();
                                  runSearch('');
                                },
                              ),
                        border: const OutlineInputBorder(),
                        isDense: true,
                      ),
                      onChanged: (value) => runSearch(value),
                    ),
                    const SizedBox(height: 12),
                    Expanded(
                      child: currentError != null
                          ? Center(child: Text(currentError!))
                          : items.isEmpty
                              ? const Center(child: Text('Sınıf bulunamadı.'))
                              : ListView.separated(
                                  itemCount: items.length,
                                  separatorBuilder: (_, __) =>
                                      const Divider(height: 1),
                                  itemBuilder: (context, index) {
                                    final item = items[index] as Map;
                                    final title = item['title']?.toString() ??
                                        item['name']?.toString() ??
                                        'Sınıf';

                                    return ListTile(
                                      leading: const Icon(
                                        Icons.class_outlined,
                                      ),
                                      title: Text(title),
                                      onTap: () => Navigator.of(sheetContext)
                                          .pop(item),
                                    );
                                  },
                                ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );

    if (selectedGrade != null && mounted) {
      final gradeId = int.tryParse(selectedGrade['id']?.toString() ?? '');
      final title = selectedGrade['title']?.toString() ??
          selectedGrade['name']?.toString() ??
          'Sınıf';

      if (gradeId != null) {
        setState(() {
          _selectedGradeId = gradeId;
          _selectedGradeTitle = title;
        });
        _fetchLessons(gradeId, reset: true);
      }
    }
  }

  Future<void> _fetchLessons(int gradeId, {bool reset = true}) async {
    if (reset) {
      setState(() {
        _isLoading = true;
        _isLoadingMore = false;
        _error = null;
        _currentPage = 1;
        _lastPage = null;
        _hasMore = true;
      });
    } else {
      if (_isLoadingMore || !_hasMore) return;
      setState(() {
        _isLoadingMore = true;
      });
    }

    final targetPage = reset ? 1 : _currentPage + 1;

    try {
      final dio = _buildDio();
      final response = await dio.get(
        '/lessons',
        queryParameters: {
          'grade_id': gradeId,
          'page': targetPage,
        },
      );

      final body = response.data;
      final hasBodyMap = body is Map;
      final rawData = hasBodyMap ? body['data'] : null;
      final parsedLessons = rawData is List
          ? rawData
              .where((e) => e is Map)
              .map((e) => Map.of(e as Map))
              .toList()
          : [];

      final meta = hasBodyMap ? body['meta'] : null;
      final metaMap = meta is Map ? meta : null;
      final responsePage =
          int.tryParse(metaMap?['current_page']?.toString() ?? '') ??
              targetPage;
      final parsedLastPage =
          int.tryParse(metaMap?['last_page']?.toString() ?? '');
      final metaTotal =
          int.tryParse(metaMap?['total']?.toString() ?? '');

      if (!mounted) return;
      setState(() {
        final mergedLessons = reset
            ? parsedLessons
            : [..._lessons, ...parsedLessons];

        _lessons = mergedLessons;
        _currentPage = responsePage;
        _lastPage = parsedLastPage;
        _total = metaTotal ??
            (parsedLessons.length < 10 && reset
                ? parsedLessons.length
                : (_total > mergedLessons.length ? _total : mergedLessons.length));

        if (parsedLastPage != null) {
          _hasMore = responsePage < parsedLastPage && parsedLessons.isNotEmpty;
        } else if (metaTotal != null) {
          _hasMore = mergedLessons.length < metaTotal && parsedLessons.isNotEmpty;
        } else {
          _hasMore = parsedLessons.isNotEmpty;
        }
      });
    } on DioException catch (e) {
      if (!mounted) return;
      if (e.response?.statusCode == 401) {
        widget.onUnauthorized();
        return;
      }
      final respData = e.response?.data;
      final msg = respData is Map
          ? (respData['message']?.toString() ?? e.message)
          : e.message;
      final errorMessage =
          (msg != null && msg.isNotEmpty) ? msg : 'Dersler yüklenemedi.';

      setState(() {
        if (reset) {
          _error = errorMessage;
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(errorMessage)),
          );
        }
      });
    } catch (e) {
      if (!mounted) return;
      final errorMessage = e.toString().replaceFirst('Exception: ', '');
      setState(() {
        if (reset) {
          _error = errorMessage;
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(errorMessage)),
          );
        }
      });
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _isLoadingMore = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final activeGradeText = _selectedGradeTitle ?? 'Sınıf seçilmedi';
    final displayCount = _lessons.length + (_isLoadingMore ? 1 : 0);

    return Scaffold(
      appBar: AppBar(
        title: Text('Dersler (Toplam: $_total)'),
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: OutlinedButton(
              onPressed: _isGradesLoading ? null : _openGradeLookup,
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: Row(
                children: [
                  const Icon(Icons.class_outlined),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text(
                          'Sınıf Seç',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                        Text(
                          activeGradeText,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                color: colorScheme.onSurfaceVariant,
                              ),
                        ),
                      ],
                    ),
                  ),
                  if (_isGradesLoading)
                    const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  else
                    const Icon(Icons.keyboard_arrow_down_rounded),
                ],
              ),
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: () => _fetchLessons(_selectedGradeId, reset: true),
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : _error != null
                      ? ListView(
                          controller: _scrollController,
                          padding: const EdgeInsets.all(16),
                          children: [
                            Text(
                              _error!,
                              style: TextStyle(color: colorScheme.error),
                            ),
                          ],
                        )
                      : _lessons.isEmpty
                          ? ListView(
                              controller: _scrollController,
                              padding: const EdgeInsets.all(16),
                              children: const [
                                Text('Kayıtlı ders bulunamadı.'),
                              ],
                            )
                          : ListView.separated(
                              controller: _scrollController,
                              padding: const EdgeInsets.all(16),
                              itemCount: displayCount,
                              separatorBuilder: (_, __) =>
                                  const SizedBox(height: 10),
                              itemBuilder: (context, index) {
                                if (index >= _lessons.length) {
                                  return const Padding(
                                    padding: EdgeInsets.symmetric(vertical: 12),
                                    child: Center(
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2.5,
                                      ),
                                    ),
                                  );
                                }

                                final lesson = _lessons[index] as Map;
                                final weekNumber = _extractWeekNumber(lesson);
                                final weekTitle = _formatWeekTitle(lesson);
                                final lessonTitle =
                                    lesson['title']?.toString() ??
                                        lesson['name']?.toString() ??
                                        'Ders';
                                final description =
                                    lesson['description']?.toString() ?? '';
                                final statusKey = _normalizeStatusKey(lesson);
                                final statusText = _statusLabel(statusKey);
                                final badgeBg = _statusBackgroundColor(statusKey);
                                final badgeFg = _statusForegroundColor(statusKey);
                                final badgeBorder = _statusBorderColor(statusKey);

                                return Card(
                                  elevation: 0,
                                  clipBehavior: Clip.antiAlias,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                    side: BorderSide(
                                      color: colorScheme.outlineVariant,
                                    ),
                                  ),
                                  child: IntrinsicHeight(
                                    child: Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        Container(
                                          width: 58,
                                          decoration: BoxDecoration(
                                            color: badgeBg,
                                            border: Border(
                                              right: BorderSide(
                                                color: badgeBorder,
                                              ),
                                            ),
                                          ),
                                          child: Column(
                                            mainAxisAlignment:
                                                MainAxisAlignment.center,
                                            children: [
                                              Icon(
                                                Icons.calendar_view_week_rounded,
                                                size: 16,
                                                color: badgeFg,
                                              ),
                                              const SizedBox(height: 4),
                                              Text(
                                                weekNumber,
                                                textAlign: TextAlign.center,
                                                style: Theme.of(context)
                                                    .textTheme
                                                    .titleLarge
                                                    ?.copyWith(
                                                      color: badgeFg,
                                                      fontWeight:
                                                          FontWeight.w800,
                                                    ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        Expanded(
                                          child: Padding(
                                            padding: const EdgeInsets.all(14),
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Row(
                                                  children: [
                                                    Expanded(
                                                      child: Text(
                                                        weekTitle,
                                                        style: Theme.of(context)
                                                            .textTheme
                                                            .titleMedium
                                                            ?.copyWith(
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w700,
                                                            ),
                                                      ),
                                                    ),
                                                    Container(
                                                      padding: const EdgeInsets
                                                          .symmetric(
                                                        horizontal: 10,
                                                        vertical: 4,
                                                      ),
                                                      decoration: BoxDecoration(
                                                        color: badgeBg,
                                                        borderRadius:
                                                            BorderRadius
                                                                .circular(20),
                                                        border: Border.all(
                                                          color: badgeBorder,
                                                        ),
                                                      ),
                                                      child: Text(
                                                        statusText,
                                                        style: Theme.of(context)
                                                            .textTheme
                                                            .labelSmall
                                                            ?.copyWith(
                                                              color: badgeFg,
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w700,
                                                            ),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                                const SizedBox(height: 6),
                                                Text(
                                                  lessonTitle,
                                                  style: Theme.of(context)
                                                      .textTheme
                                                      .bodyMedium
                                                      ?.copyWith(
                                                        fontWeight:
                                                            FontWeight.w600,
                                                      ),
                                                ),
                                                if (description.isNotEmpty) ...[
                                                  const SizedBox(height: 4),
                                                  Text(
                                                    description,
                                                    style: Theme.of(context)
                                                        .textTheme
                                                        .bodySmall
                                                        ?.copyWith(
                                                          color: colorScheme
                                                              .onSurfaceVariant,
                                                        ),
                                                  ),
                                                ],
                                              ],
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
            ),
          ),
        ],
      ),
    );
  }
}