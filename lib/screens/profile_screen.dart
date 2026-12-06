import 'package:flutter/material.dart';
import '../models/auth_models.dart';
import '../services/auth_service.dart';

class ProfileScreen extends StatefulWidget {
  final AuthService authService;
  final LoginResponse? initialLogin;
  final VoidCallback onLogout;

  const ProfileScreen({
    super.key,
    required this.authService,
    this.initialLogin,
    required this.onLogout,
  });

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  UserModel? _user;
  bool _isLoading = true;
  bool _isLoggingOut = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _user = widget.initialLogin?.user;
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final profile = await widget.authService.me();
      if (!mounted) return;
      setState(() {
        _user = profile;
      });
    } catch (e) {
      if (!mounted) return;
      if (widget.authService.token == null) {
        widget.onLogout();
        return;
      }
      final msg = e.toString().replaceFirst('Exception: ', '');
      setState(() {
        _error = msg.isNotEmpty ? msg : 'Profil bilgileri alınamadı.';
      });
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _handleLogout() async {
    setState(() {
      _isLoggingOut = true;
    });

    try {
      await widget.authService.logout();
    } catch (_) {
    } finally {
      if (mounted) {
        setState(() {
          _isLoggingOut = false;
        });
        widget.onLogout();
      }
    }
  }

  void _showAccountDetails(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Hesap Bilgileri',
                  style: Theme.of(sheetContext).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                ),
                const SizedBox(height: 12),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.person_outline),
                  title: const Text('Ad Soyad'),
                  subtitle: Text(_user?.name ?? 'Kullanıcı'),
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.email_outlined),
                  title: const Text('E-posta'),
                  subtitle: Text(_user?.email ?? '-'),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  String _getInitials(String name) {
    final parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .toList();
    if (parts.isEmpty) return 'U';
    if (parts.length == 1) {
      return parts.first.substring(0, 1).toUpperCase();
    }
    return (parts.first.substring(0, 1) + parts.last.substring(0, 1))
        .toUpperCase();
  }

  Widget _buildDefaultAvatar(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final name = _user?.name ?? '';

    return Stack(
      alignment: Alignment.bottomRight,
      children: [
        CircleAvatar(
          radius: 42,
          backgroundColor: colorScheme.primaryContainer,
          foregroundColor: colorScheme.onPrimaryContainer,
          child: name.isNotEmpty && name != 'Kullanıcı'
              ? Text(
                  _getInitials(name),
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                )
              : const Icon(Icons.person, size: 42),
        ),
        Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: colorScheme.primary,
            shape: BoxShape.circle,
            border: Border.all(
              color: colorScheme.surface,
              width: 2,
            ),
          ),
          child: Icon(
            Icons.camera_alt_outlined,
            size: 14,
            color: colorScheme.onPrimary,
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Profil'),
        actions: [
          IconButton(
            onPressed: _isLoading ? null : _loadProfile,
            tooltip: 'Profili Yenile',
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(_error!, textAlign: TextAlign.center),
                        const SizedBox(height: 12),
                        FilledButton(
                          onPressed: _loadProfile,
                          child: const Text('Tekrar Dene'),
                        ),
                      ],
                    ),
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _loadProfile,
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      Card(
                        elevation: 0,
                        color: colorScheme.surfaceContainerLow,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                          side: BorderSide(color: colorScheme.outlineVariant),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Row(
                            children: [
                              _buildDefaultAvatar(context),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      _user?.name ?? 'Kullanıcı',
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleMedium
                                          ?.copyWith(
                                            fontWeight: FontWeight.w600,
                                          ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      _user?.email ?? '-',
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodyMedium
                                          ?.copyWith(
                                            color: colorScheme.onSurfaceVariant,
                                          ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Kullanıcı Menüsü',
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                              fontWeight: FontWeight.w600,
                            ),
                      ),
                      const SizedBox(height: 6),
                      Card(
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                          side: BorderSide(color: colorScheme.outlineVariant),
                        ),
                        child: Column(
                          children: [
                            ListTile(
                              leading: const Icon(Icons.person_outline),
                              title: const Text('Hesap Bilgileri'),
                              subtitle: const Text('Ad ve e-posta detaylarını gör'),
                              trailing: const Icon(Icons.chevron_right),
                              onTap: () => _showAccountDetails(context),
                            ),
                            const Divider(height: 1),
                            ListTile(
                              leading: const Icon(Icons.refresh),
                              title: const Text('Profili Yenile'),
                              subtitle: const Text('/auth/me verisini güncelle'),
                              trailing: const Icon(Icons.chevron_right),
                              onTap: _isLoading ? null : _loadProfile,
                            ),
                            const Divider(height: 1),
                            ListTile(
                              leading: Icon(
                                Icons.logout,
                                color: colorScheme.error,
                              ),
                              title: Text(
                                'Çıkış Yap',
                                style: TextStyle(color: colorScheme.error),
                              ),
                              subtitle: const Text('Oturumu sonlandır ve giriş ekranına dön'),
                              onTap: _isLoggingOut ? null : _handleLogout,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
    );
  }
}