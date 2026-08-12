import 'dart:math';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_theme.dart';
import '../../features/search/search_provider.dart';
import '../../services/gallery_service.dart';
import '../../widgets/shared_widgets.dart';

/// Écran d'accueil — point d'entrée de FaceFind
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen>
    with TickerProviderStateMixin {
  late AnimationController _heroController;
  late AnimationController _particleController;
  late Animation<double> _heroFade;
  late Animation<Offset> _heroSlide;
  late Animation<double> _logoScale;

  final GalleryService _galleryService = GalleryService();
  bool _permissionGranted = false;
  bool _checkingPermission = true;

  @override
  void initState() {
    super.initState();

    _heroController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    _particleController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4),
    )..repeat();

    _heroFade = CurvedAnimation(
      parent: _heroController,
      curve: const Interval(0.0, 0.6, curve: Curves.easeOut),
    );
    _heroSlide = Tween<Offset>(
      begin: const Offset(0, 0.15),
      end: Offset.zero,
    ).animate(CurvedAnimation(
      parent: _heroController,
      curve: const Interval(0.0, 0.7, curve: Curves.easeOut),
    ));
    _logoScale = Tween<double>(begin: 0.5, end: 1.0).animate(
      CurvedAnimation(
        parent: _heroController,
        curve: const Interval(0.0, 0.5, curve: Curves.elasticOut),
      ),
    );

    _heroController.forward();
    _checkGalleryPermission();

    // Initialiser le modèle TFLite en arrière-plan
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<SearchProvider>().initializeModel();
    });
  }

  Future<void> _checkGalleryPermission() async {
    final granted = await _galleryService.hasPermission();
    if (mounted) {
      setState(() {
        _permissionGranted = granted;
        _checkingPermission = false;
      });
    }
  }

  Future<void> _requestPermission() async {
    final granted = await _galleryService.requestPermission();
    if (mounted) {
      setState(() => _permissionGranted = granted);
      if (!granted) {
        _showPermissionDialog();
      }
    }
  }

  void _showPermissionDialog() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.bgCard,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(
            color: AppTheme.accentPrimary.withValues(alpha: 0.3),
          ),
        ),
        title: const Text(
          'Accès à la galerie',
          style: TextStyle(
            color: AppTheme.textPrimary,
            fontWeight: FontWeight.w700,
          ),
        ),
        content: const Text(
          'FaceFind a besoin d\'accéder à votre galerie pour rechercher des visages similaires. '
          'Veuillez autoriser l\'accès dans les paramètres.',
          style: TextStyle(color: AppTheme.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Annuler',
                style: TextStyle(color: AppTheme.textMuted)),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(ctx);
              _galleryService.openSettings();
            },
            child: const Text('Paramètres'),
          ),
        ],
      ),
    );
  }

  void _navigateToSearch() {
    if (!_permissionGranted) {
      _requestPermission();
      return;
    }
    Navigator.pushNamed(context, '/search');
  }

  @override
  void dispose() {
    _heroController.dispose();
    _particleController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          // Fond animé avec particules
          _buildAnimatedBackground(),

          // Contenu principal
          SafeArea(
            child: FadeTransition(
              opacity: _heroFade,
              child: SlideTransition(
                position: _heroSlide,
                child: Column(
                  children: [
                    const SizedBox(height: 60),
                    _buildLogo(),
                    const SizedBox(height: 48),
                    _buildHeroText(),
                    const SizedBox(height: 48),
                    _buildFeatureCards(),
                    const Spacer(),
                    _buildBottomActions(),
                    const SizedBox(height: 48),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAnimatedBackground() {
    return AnimatedBuilder(
      animation: _particleController,
      builder: (_, __) {
        return CustomPaint(
          painter: _BackgroundPainter(_particleController.value),
          size: Size.infinite,
        );
      },
    );
  }

  Widget _buildLogo() {
    return ScaleTransition(
      scale: _logoScale,
      child: Column(
        children: [
          Container(
            width: 96,
            height: 96,
            decoration: BoxDecoration(
              gradient: AppTheme.primaryGradient,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: AppTheme.accentPrimary.withValues(alpha: 0.5),
                  blurRadius: 40,
                  spreadRadius: 5,
                ),
              ],
            ),
            child: const Icon(
              Icons.face_retouching_natural,
              color: Colors.white,
              size: 48,
            ),
          ),
          const SizedBox(height: 16),
          ShaderMask(
            shaderCallback: (bounds) =>
                AppTheme.primaryGradient.createShader(bounds),
            child: const Text(
              'FaceFind',
              style: TextStyle(
                fontSize: 36,
                fontWeight: FontWeight.w800,
                color: Colors.white,
                letterSpacing: -1.5,
              ),
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Reconnaissance faciale intelligente',
            style: TextStyle(
              fontSize: 14,
              color: AppTheme.textMuted,
              letterSpacing: 0.5,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeroText() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 32),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF1A1A26), Color(0xFF141420)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: AppTheme.accentPrimary.withValues(alpha: 0.2),
                width: 1,
              ),
            ),
            child: const Text(
              'Chargez une photo d\'une personne et FaceFind retrouvera toutes ses apparitions dans votre galerie grâce à l\'intelligence artificielle.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 15,
                color: AppTheme.textSecondary,
                height: 1.6,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFeatureCards() {
    final features = [
      (Icons.security, '100% Privé', 'Aucune donnée envoyée'),
      (Icons.bolt, 'Rapide', 'IA embarquée'),
      (Icons.auto_awesome, 'Précis', 'Modèle MobileFaceNet'),
    ];

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Row(
        children: features
            .map((f) => Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: _FeatureChip(
                      icon: f.$1,
                      label: f.$2,
                      sub: f.$3,
                    ),
                  ),
                ))
            .toList(),
      ),
    );
  }

  Widget _buildBottomActions() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 32),
      child: Column(
        children: [
          if (_checkingPermission)
            const CircularProgressIndicator(
              strokeWidth: 2,
              color: AppTheme.accentPrimary,
            )
          else ...[
            GradientButton(
              label: 'Commencer la recherche',
              icon: Icons.search,
              onPressed: _navigateToSearch,
            ),
            if (!_permissionGranted) ...[
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.info_outline,
                      size: 14, color: AppTheme.accentWarning),
                  const SizedBox(width: 6),
                  Text(
                    'Accès galerie requis',
                    style: TextStyle(
                      fontSize: 12,
                      color: AppTheme.accentWarning.withValues(alpha: 0.8),
                    ),
                  ),
                ],
              ),
            ],
          ],
          const SizedBox(height: 16),
          const Text(
            'Vos photos restent sur votre appareil',
            style: TextStyle(
              fontSize: 12,
              color: AppTheme.textMuted,
            ),
          ),
        ],
      ),
    );
  }
}

class _FeatureChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final String sub;

  const _FeatureChip({
    required this.icon,
    required this.label,
    required this.sub,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
      decoration: BoxDecoration(
        color: AppTheme.bgCard,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.borderColor),
      ),
      child: Column(
        children: [
          Icon(icon, color: AppTheme.accentPrimary, size: 22),
          const SizedBox(height: 8),
          Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: AppTheme.textPrimary,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            sub,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 10,
              color: AppTheme.textMuted,
            ),
          ),
        ],
      ),
    );
  }
}

/// Peintre personnalisé pour le fond animé avec orbes lumineux
class _BackgroundPainter extends CustomPainter {
  final double t;
  _BackgroundPainter(this.t);

  @override
  void paint(Canvas canvas, Size size) {
    // Fond de base
    canvas.drawRect(
      Rect.fromLTWH(0, 0, size.width, size.height),
      Paint()..color = AppTheme.bgPrimary,
    );

    // Orbe violet (en haut à gauche)
    final orb1 = Paint()
      ..shader = RadialGradient(
        colors: [
          AppTheme.accentPrimary.withValues(alpha: 0.15),
          Colors.transparent,
        ],
      ).createShader(Rect.fromCircle(
        center: Offset(
          size.width * 0.15 + sin(t * 2 * pi) * 30,
          size.height * 0.2 + cos(t * 2 * pi) * 20,
        ),
        radius: 200,
      ));
    canvas.drawCircle(
      Offset(
        size.width * 0.15 + sin(t * 2 * pi) * 30,
        size.height * 0.2 + cos(t * 2 * pi) * 20,
      ),
      200,
      orb1,
    );

    // Orbe bleu (en bas à droite)
    final orb2 = Paint()
      ..shader = RadialGradient(
        colors: [
          AppTheme.accentSecondary.withValues(alpha: 0.12),
          Colors.transparent,
        ],
      ).createShader(Rect.fromCircle(
        center: Offset(
          size.width * 0.85 + cos(t * 2 * pi) * 25,
          size.height * 0.75 + sin(t * 2 * pi) * 30,
        ),
        radius: 180,
      ));
    canvas.drawCircle(
      Offset(
        size.width * 0.85 + cos(t * 2 * pi) * 25,
        size.height * 0.75 + sin(t * 2 * pi) * 30,
      ),
      180,
      orb2,
    );
  }

  @override
  bool shouldRepaint(_BackgroundPainter old) => old.t != t;
}
