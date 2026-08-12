import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_theme.dart';
import '../../features/search/search_provider.dart';
import '../../widgets/shared_widgets.dart';

/// Écran de sélection de la photo de référence et lancement de la recherche
class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _progressController;

  @override
  void initState() {
    super.initState();
    _progressController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );
  }

  @override
  void dispose() {
    _progressController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        leading: GestureDetector(
          onTap: () {
            final provider = context.read<SearchProvider>();
            if (provider.isSearching) {
              provider.stopSearch();
            }
            Navigator.pop(context);
          },
          child: Container(
            margin: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppTheme.bgCard.withValues(alpha: 0.8),
              shape: BoxShape.circle,
              border: Border.all(color: AppTheme.borderColor),
            ),
            child: const Icon(Icons.arrow_back_ios_new,
                size: 16, color: AppTheme.textPrimary),
          ),
        ),
        title: const Text('Nouvelle recherche'),
      ),
      body: Container(
        decoration: const BoxDecoration(
          gradient: AppTheme.bgGradient,
        ),
        child: SafeArea(
          child: Consumer<SearchProvider>(
            builder: (context, provider, _) {
              return Column(
                children: [
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const SizedBox(height: 8),
                          // Section photo de référence
                          _buildReferenceSection(provider),
                          const SizedBox(height: 24),
                          // Section recherche en cours
                          if (provider.isSearching ||
                              provider.searchState.isComplete)
                            _buildSearchProgress(provider),
                        ],
                      ),
                    ),
                  ),
                  // Barre d'action en bas
                  _buildBottomBar(context, provider),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  // ============================================================
  // Section : Photo de référence
  // ============================================================

  Widget _buildReferenceSection(SearchProvider provider) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 6,
              height: 20,
              decoration: BoxDecoration(
                gradient: AppTheme.primaryGradient,
                borderRadius: BorderRadius.circular(3),
              ),
            ),
            const SizedBox(width: 10),
            const Text(
              'Photo de référence',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: AppTheme.textPrimary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        _buildReferenceCard(provider),
        if (provider.referenceError != null) ...[
          const SizedBox(height: 12),
          StatusCard(
            icon: Icons.warning_amber_rounded,
            title: 'Photo invalide',
            subtitle: provider.referenceError,
            color: AppTheme.accentWarning,
          ),
        ],
        if (provider.referenceHasFace &&
            provider.referenceEmbedding != null) ...[
          const SizedBox(height: 12),
          StatusCard(
            icon: Icons.check_circle_outline,
            title: 'Visage détecté',
            subtitle: 'L\'empreinte faciale a été extraite avec succès',
            color: AppTheme.accentSuccess,
          ),
        ],
      ],
    );
  }

  Widget _buildReferenceCard(SearchProvider provider) {
    final hasPhoto = provider.referencePath != null;

    return GestureDetector(
      onTap: provider.isSearching ? null : () => _showPickerOptions(provider),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        height: 220,
        decoration: BoxDecoration(
          color: AppTheme.bgCard,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: provider.referenceHasFace
                ? AppTheme.accentSuccess.withValues(alpha: 0.5)
                : provider.referenceError != null
                    ? AppTheme.accentWarning.withValues(alpha: 0.5)
                    : AppTheme.borderColor,
            width: provider.referenceHasFace ? 1.5 : 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: hasPhoto
            ? Stack(
                fit: StackFit.expand,
                children: [
                  Image.file(
                    File(provider.referencePath!),
                    fit: BoxFit.cover,
                  ),
                  // Overlay sombre en bas
                  Positioned(
                    bottom: 0,
                    left: 0,
                    right: 0,
                    child: Container(
                      height: 70,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.bottomCenter,
                          end: Alignment.topCenter,
                          colors: [
                            Colors.black.withValues(alpha: 0.7),
                            Colors.transparent,
                          ],
                        ),
                      ),
                    ),
                  ),
                  // Bouton changer
                  if (!provider.isSearching)
                    Positioned(
                      bottom: 12,
                      right: 12,
                      child: GestureDetector(
                        onTap: () => _showPickerOptions(provider),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 6),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.6),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                                color: Colors.white.withValues(alpha: 0.3)),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.edit, size: 12, color: Colors.white),
                              SizedBox(width: 4),
                              Text(
                                'Changer',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Colors.white,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  // Indicateur de détection faciale
                  if (provider.referenceHasFace)
                    Positioned(
                      top: 12,
                      right: 12,
                      child: Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: AppTheme.accentSuccess.withValues(alpha: 0.9),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.face, size: 16,
                            color: Colors.white),
                      ),
                    ),
                ],
              )
            : Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 64,
                    height: 64,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          AppTheme.accentPrimary.withValues(alpha: 0.15),
                          AppTheme.accentSecondary.withValues(alpha: 0.15),
                        ],
                      ),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.add_photo_alternate_outlined,
                      size: 30,
                      color: AppTheme.accentPrimary,
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Appuyez pour choisir une photo',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Galerie ou caméra',
                    style: TextStyle(
                      fontSize: 13,
                      color: AppTheme.textMuted,
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  void _showPickerOptions(SearchProvider provider) {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppTheme.bgCard,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: AppTheme.borderColor,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 24),
            const Text(
              'Choisir la photo de référence',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: AppTheme.textPrimary,
              ),
            ),
            const SizedBox(height: 24),
            _PickerOption(
              icon: Icons.photo_library_outlined,
              label: 'Depuis la galerie',
              onTap: () {
                Navigator.pop(ctx);
                provider.pickReferencePhoto();
              },
            ),
            const SizedBox(height: 12),
            _PickerOption(
              icon: Icons.camera_alt_outlined,
              label: 'Prendre une photo',
              onTap: () {
                Navigator.pop(ctx);
                provider.captureReferencePhoto();
              },
            ),
            if (provider.referencePath != null) ...[
              const SizedBox(height: 12),
              _PickerOption(
                icon: Icons.delete_outline,
                label: 'Supprimer la référence',
                color: AppTheme.accentError,
                onTap: () {
                  Navigator.pop(ctx);
                  provider.reset();
                },
              ),
            ],
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  // ============================================================
  // Section : Progression de la recherche
  // ============================================================

  Widget _buildSearchProgress(SearchProvider provider) {
    final state = provider.searchState;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 6,
              height: 20,
              decoration: BoxDecoration(
                gradient: state.isComplete
                    ? AppTheme.successGradient
                    : AppTheme.primaryGradient,
                borderRadius: BorderRadius.circular(3),
              ),
            ),
            const SizedBox(width: 10),
            Text(
              state.isComplete ? 'Recherche terminée' : 'Recherche en cours',
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: AppTheme.textPrimary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        // Carte de progression
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: AppTheme.bgCard,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppTheme.borderColor),
          ),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${state.processedPhotos} / ${state.totalPhotos}',
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                      const Text(
                        'photos analysées',
                        style: TextStyle(
                          fontSize: 13,
                          color: AppTheme.textMuted,
                        ),
                      ),
                    ],
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        '${state.matches.length}',
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.accentSuccess,
                        ),
                      ),
                      const Text(
                        'correspondances',
                        style: TextStyle(
                          fontSize: 13,
                          color: AppTheme.textMuted,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 16),
              // Barre de progression
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: state.progress,
                  backgroundColor: AppTheme.bgCardElevated,
                  valueColor: AlwaysStoppedAnimation<Color>(
                    state.isComplete
                        ? AppTheme.accentSuccess
                        : AppTheme.accentPrimary,
                  ),
                  minHeight: 8,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Text(
                    '${(state.progress * 100).toStringAsFixed(0)}%',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: state.isComplete
                          ? AppTheme.accentSuccess
                          : AppTheme.accentPrimary,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ============================================================
  // Barre d'actions du bas
  // ============================================================

  Widget _buildBottomBar(BuildContext context, SearchProvider provider) {
    final canSearch = provider.referenceHasFace &&
        provider.referenceEmbedding != null &&
        !provider.isSearching;
    final hasResults = provider.searchState.isComplete &&
        provider.searchState.matches.isNotEmpty;

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppTheme.bgSecondary,
        border: const Border(
          top: BorderSide(color: AppTheme.dividerColor),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (provider.isSearching)
            GradientButton(
              label: 'Arrêter la recherche',
              icon: Icons.stop_circle_outlined,
              onPressed: provider.stopSearch,
            )
          else if (hasResults)
            GradientButton(
              label: 'Voir les ${provider.searchState.matches.length} résultats',
              icon: Icons.photo_library,
              onPressed: () => Navigator.pushNamed(context, '/results'),
            )
          else
            GradientButton(
              label: 'Lancer la recherche',
              icon: Icons.search,
              onPressed: canSearch ? provider.startSearch : null,
            ),
        ],
      ),
    );
  }
}

class _PickerOption extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color? color;

  const _PickerOption({
    required this.icon,
    required this.label,
    required this.onTap,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final c = color ?? AppTheme.textPrimary;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: AppTheme.bgCardElevated,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: color != null ? color!.withValues(alpha: 0.3) : AppTheme.borderColor,
          ),
        ),
        child: Row(
          children: [
            Icon(icon, color: c, size: 22),
            const SizedBox(width: 14),
            Text(
              label,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w500,
                color: c,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
