import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/locale_cubit.dart';
import '../../data/repositories/auth_repository.dart';
import '../../l10n/app_localizations.dart';
import 'auth_bloc.dart';

class LoginScreen extends StatelessWidget {
  const LoginScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => AuthBloc(AuthRepository()),
      child: const _LoginView(),
    );
  }
}

class _LoginView extends StatefulWidget {
  const _LoginView();
  @override
  State<_LoginView> createState() => _LoginViewState();
}

class _LoginViewState extends State<_LoginView> {
  final _emailCtrl = TextEditingController();
  final _pwCtrl = TextEditingController();
  bool _showForm = false;
  bool _saveId = false;
  bool _savePw = false;
  bool _obscurePw = true;

  static const _keyEmail = 'saved_email';
  static const _keyPw = 'saved_pw';
  static const _keySaveId = 'save_id';
  static const _keySavePw = 'save_pw';

  @override
  void initState() {
    super.initState();
    _loadSaved();
  }

  Future<void> _loadSaved() async {
    final prefs = await SharedPreferences.getInstance();
    final saveId = prefs.getBool(_keySaveId) ?? false;
    final savePw = prefs.getBool(_keySavePw) ?? false;
    if (saveId) _emailCtrl.text = prefs.getString(_keyEmail) ?? '';
    if (savePw) _pwCtrl.text = prefs.getString(_keyPw) ?? '';
    if (mounted) setState(() { _saveId = saveId; _savePw = savePw; });
    if (_emailCtrl.text.isNotEmpty) setState(() => _showForm = true);
  }

  Future<void> _persistCredentials() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keySaveId, _saveId);
    await prefs.setBool(_keySavePw, _savePw);
    if (_saveId) {
      await prefs.setString(_keyEmail, _emailCtrl.text);
    } else {
      await prefs.remove(_keyEmail);
    }
    if (_savePw) {
      await prefs.setString(_keyPw, _pwCtrl.text);
    } else {
      await prefs.remove(_keyPw);
    }
  }

  @override
  void dispose() {
    _emailCtrl.dispose();
    _pwCtrl.dispose();
    super.dispose();
  }

  String _errorMessage(BuildContext context, AuthFailure state) {
    final l10n = AppLocalizations.of(context);
    return switch (state.code) {
      AuthErrorCode.required => l10n.authErrRequired,
      AuthErrorCode.passwordTooShort => l10n.authErrPasswordShort,
      AuthErrorCode.invalidCredentials => l10n.authErrInvalidCredentials,
      AuthErrorCode.emailInUse => l10n.authErrEmailInUse,
      AuthErrorCode.invalidInput => l10n.authErrInvalidInput,
      AuthErrorCode.network => l10n.authErrNetwork,
      AuthErrorCode.unknown => state.message,
    };
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF1C1510),
      body: BlocListener<AuthBloc, AuthState>(
        listener: (ctx, state) {
          if (state is AuthSuccess) {
            _persistCredentials();
            ctx.go('/');
          }
          if (state is AuthFailure) {
            ScaffoldMessenger.of(ctx).showSnackBar(
              SnackBar(content: Text(_errorMessage(ctx, state))),
            );
          }
        },
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 400),
          child: _showForm
              ? _buildForm(context)
              : _buildIntro(context),
        ),
      ),
    );
  }

  Widget _buildIntro(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final size = MediaQuery.of(context).size;
    return Stack(
      key: const ValueKey('intro'),
      children: [
        Container(
          width: double.infinity,
          height: double.infinity,
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color(0xFF2A1F14),
                Color(0xFF1C1510),
                Color(0xFF0E0B08),
              ],
              stops: [0, 0.5, 1],
            ),
          ),
        ),
        Positioned(
          top: -size.height * 0.15,
          right: -size.width * 0.2,
          child: Container(
            width: size.width * 0.8,
            height: size.width * 0.8,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: const Color(0xFF8B7355).withValues(alpha: 0.15),
                width: 1,
              ),
            ),
          ),
        ),
        Positioned(
          bottom: size.height * 0.15,
          left: -size.width * 0.3,
          child: Container(
            width: size.width * 0.7,
            height: size.width * 0.7,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: const Color(0xFF8B7355).withValues(alpha: 0.1),
                width: 1,
              ),
            ),
          ),
        ),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 36),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Spacer(flex: 1),
                Text(
                  'MY',
                  style: GoogleFonts.playfairDisplay(
                    fontSize: 72,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                    height: 0.9,
                    letterSpacing: -2,
                  ).copyWith(fontFamilyFallback: const ['ChosunSm']),
                ),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'STORAGE',
                    style: GoogleFonts.playfairDisplay(
                      fontSize: 72,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF8B7355),
                      height: 0.9,
                      letterSpacing: -2,
                    ).copyWith(fontFamilyFallback: const ['ChosunSm']),
                  ),
                ),
                const SizedBox(height: 20),
                Container(width: 40, height: 1, color: const Color(0xFF8B7355)),
                const SizedBox(height: 14),
                Text(
                  l10n.loginSubtitle,
                  style: GoogleFonts.cormorant(
                    fontSize: 16,
                    color: const Color(0xFF9B8E7E),
                    letterSpacing: 2,
                    fontWeight: FontWeight.w400,
                  ).copyWith(fontFamilyFallback: const ['ChosunSm']),
                ),
                const Spacer(flex: 1),
                Center(
                  child: ShaderMask(
                    shaderCallback: (rect) => LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Colors.white, Colors.white, Colors.transparent],
                      stops: const [0.0, 0.75, 1.0],
                    ).createShader(rect),
                    blendMode: BlendMode.dstIn,
                    child: Image.asset(
                      'assets/images/character.png',
                      width: size.width * 0.65,
                    ),
                  ),
                ),
                const Spacer(flex: 1),
                GestureDetector(
                  onTap: () => setState(() => _showForm = true),
                  child: Container(
                    width: double.infinity,
                    height: 54,
                    color: const Color(0xFF8B7355),
                    alignment: Alignment.center,
                    child: Text(
                      'ENTER',
                      style: GoogleFonts.inter(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 3,
                        color: const Color(0xFFFFFBF7),
                      ).copyWith(fontFamilyFallback: const ['ChosunSm']),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Center(
                  child: GestureDetector(
                    onTap: () => context.push('/signup'),
                    child: Text(
                      'New here?  JOIN',
                      style: GoogleFonts.inter(
                        fontSize: 11,
                        color: const Color(0xFF6B5E50),
                        letterSpacing: 1,
                      ).copyWith(fontFamilyFallback: const ['ChosunSm']),
                    ),
                  ),
                ),
                const SizedBox(height: 48),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildForm(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      key: const ValueKey('form'),
      children: [
        Container(
          width: double.infinity,
          color: const Color(0xFF1C1510),
          child: SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(32, 32, 32, 36),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'MYSTORAGE',
                    style: GoogleFonts.cormorant(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 4,
                      color: const Color(0xFF8B7355),
                    ).copyWith(fontFamilyFallback: const ['ChosunSm']),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Welcome\nBack.',
                    style: GoogleFonts.playfairDisplay(
                      fontSize: 40,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                      height: 1.1,
                      letterSpacing: -1,
                    ).copyWith(fontFamilyFallback: const ['ChosunSm']),
                  ),
                ],
              ),
            ),
          ),
        ),
        Expanded(
          child: Container(
            color: const Color(0xFFF7F3EE),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(32, 36, 32, 32),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    controller: _emailCtrl,
                    keyboardType: TextInputType.emailAddress,
                    style: GoogleFonts.inter(fontSize: 14, color: const Color(0xFF2C2416)).copyWith(fontFamilyFallback: const ['ChosunSm']),
                    decoration: InputDecoration(labelText: l10n.email),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _pwCtrl,
                    obscureText: _obscurePw,
                    style: GoogleFonts.inter(fontSize: 14, color: const Color(0xFF2C2416)).copyWith(fontFamilyFallback: const ['ChosunSm']),
                    decoration: InputDecoration(
                      labelText: l10n.password,
                      suffixIcon: IconButton(
                        icon: Icon(
                          _obscurePw ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                          size: 18,
                          color: const Color(0xFF9B8E7E),
                        ),
                        onPressed: () => setState(() => _obscurePw = !_obscurePw),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      _CheckOption(
                        label: l10n.saveId,
                        value: _saveId,
                        onChanged: (v) => setState(() {
                          _saveId = v;
                          if (!v) _savePw = false;
                        }),
                      ),
                      const SizedBox(width: 20),
                      _CheckOption(
                        label: l10n.savePassword,
                        value: _savePw,
                        onChanged: (v) => setState(() {
                          _savePw = v;
                          if (v) _saveId = true;
                        }),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  BlocBuilder<AuthBloc, AuthState>(
                    builder: (ctx, state) => SizedBox(
                      width: double.infinity,
                      height: 54,
                      child: FilledButton(
                        onPressed: state is AuthLoading
                            ? null
                            : () => ctx.read<AuthBloc>().add(
                                  AuthSignIn(_emailCtrl.text, _pwCtrl.text),
                                ),
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFF8B7355),
                          shape: const RoundedRectangleBorder(
                              borderRadius: BorderRadius.zero),
                        ),
                        child: state is AuthLoading
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : Text(
                                'LOGIN',
                                style: GoogleFonts.inter(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 3,
                                ).copyWith(fontFamilyFallback: const ['ChosunSm']),
                              ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      const Expanded(child: Divider(color: Color(0xFFE8E0D5))),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Text(
                          'OR',
                          style: GoogleFonts.inter(
                            fontSize: 10,
                            color: const Color(0xFF9B8E7E),
                            letterSpacing: 2,
                          ).copyWith(fontFamilyFallback: const ['ChosunSm']),
                        ),
                      ),
                      const Expanded(child: Divider(color: Color(0xFFE8E0D5))),
                    ],
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    height: 54,
                    child: OutlinedButton(
                      onPressed: () => context.push('/signup'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFF2C2416),
                        side: const BorderSide(color: Color(0xFFE8E0D5)),
                        shape: const RoundedRectangleBorder(
                            borderRadius: BorderRadius.zero),
                      ),
                      child: Text(
                        'JOIN',
                        style: GoogleFonts.inter(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 3,
                        ).copyWith(fontFamilyFallback: const ['ChosunSm']),
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  Center(
                    child: GestureDetector(
                      onTap: () => setState(() => _showForm = false),
                      child: Text(
                        l10n.back,
                        style: GoogleFonts.inter(
                          fontSize: 11,
                          color: const Color(0xFF9B8E7E),
                          letterSpacing: 1,
                        ).copyWith(fontFamilyFallback: const ['ChosunSm']),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  BlocBuilder<LocaleCubit, Locale>(
                    builder: (ctx, locale) => Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        GestureDetector(
                          onTap: () => ctx.read<LocaleCubit>().setLocale(const Locale('ko')),
                          child: Text(
                            '한국어',
                            style: GoogleFonts.inter(
                              fontSize: 11,
                              color: locale.languageCode == 'ko'
                                  ? const Color(0xFF8B7355)
                                  : const Color(0xFFBBB0A5),
                              letterSpacing: 0.5,
                            ).copyWith(fontFamilyFallback: const ['ChosunSm']),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          child: Text(
                            '|',
                            style: GoogleFonts.inter(
                              fontSize: 11,
                              color: const Color(0xFFBBB0A5),
                            ),
                          ),
                        ),
                        GestureDetector(
                          onTap: () => ctx.read<LocaleCubit>().setLocale(const Locale('en')),
                          child: Text(
                            'English',
                            style: GoogleFonts.inter(
                              fontSize: 11,
                              color: locale.languageCode == 'en'
                                  ? const Color(0xFF8B7355)
                                  : const Color(0xFFBBB0A5),
                              letterSpacing: 0.5,
                            ).copyWith(fontFamilyFallback: const ['ChosunSm']),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _CheckOption extends StatelessWidget {
  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;
  const _CheckOption({required this.label, required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => onChanged(!value),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 18,
            height: 18,
            child: Checkbox(
              value: value,
              onChanged: (v) => onChanged(v ?? false),
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              activeColor: const Color(0xFF8B7355),
              side: const BorderSide(color: Color(0xFFE8E0D5)),
              shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
            ),
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: GoogleFonts.inter(
              fontSize: 12,
              color: const Color(0xFF9B8E7E),
              letterSpacing: 0.3,
            ).copyWith(fontFamilyFallback: const ['ChosunSm']),
          ),
        ],
      ),
    );
  }
}
