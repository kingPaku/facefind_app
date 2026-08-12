import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_theme.dart';
import '../../features/search/search_provider.dart';
import '../../models/face_match.dart';
import '../../widgets/shared_widgets.dart';

/// Écran des résultats de la recherche faciale
class ResultsScreen extends StatefulWidget {
  const ResultsScreen({super.key});

  @override
  State<ResultsScreen> createState() => _ResultsScreenState();
}

class _ResultsScreenState extends State<ResultsScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _fadeController;
  MatchQuality? _filterQuality;

  @override
  void initState() {
    super.initState();
    _fadeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    )..forward();
  }

  @override
  void dispose() {
    _fadeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        leading: GestureDetector(
          onTap: () => Navigator.pop(context),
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
        title: const Text('Résultats'),
        actions: [
          _buildFilterButton(),
          const SizedBox(width: 16),
        ],
      ),
      body: Container(
        decoration: const BoxDecoration(gradient: AppTheme.bgGradient),
        child: Consumer<SearchProvider>(
          builder: (context, provider, _) {
            final allMatches = provider.searchState.matches;
            final matches = _filterQuality == null
                ? allMatches
                : allMatches
                    .where((m) => m.quality == _filterQuality)
                    .toList();

            return FadeTransition(
              opacity: _fadeController,
              child: Column(
                children: [
                  // Statistiques en haut
                  _buildStatsHeader(provider, allMatches),
                  // Grille de résultats
                  Expanded(
                    child: matches.isEmpty
                        ? (allMatches.isNotEmpty && _filterQuality != null
                            ? _buildFilteredEmptyState()
                            : _buildEmptyState(provider))
                        : _buildResultsGrid(matches),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildFilterButton() {
    return PopupMenuButton<MatchQuality?>(
      color: AppTheme.bgCard,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      icon: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: AppTheme.bgCard.withValues(alpha: 0.8),
              shape: BoxShape.circle,
              border: Border.all(color: AppTheme.borderColor),
            ),
            child: Icon(
              Icons.filter_list,
              size: 18,
              color: _filterQuality != null
                  ? AppTheme.accentPrimary
                  : AppTheme.textPrimary,
            ),
          ),
          if (_filterQuality != null)
            Positioned(
              top: 0,
              right: 0,
              child: Container(
                width: 8,
                height: 8,
                decoration: const BoxDecoration(
                  color: AppTheme.accentPrimary,
                  shape: BoxShape.circle,
                ),
              ),
            ),
        ],
      ),
      itemBuilder: (ctx) => [
        _buildFilterItem('Tous les résultats', null),
        _buildFilterItem('Haute confiance (≥80%)', MatchQuality.high),
        _buildFilterItem('Confiance moyenne (≥50%)', MatchQuality.medium),
        _buildFilterItem('Faible confiance (<50%)', MatchQuality.low),
      ],
      onSelected: (value) => setState(() => _filterQuality = value),
    );
  }

  PopupMenuItem<MatchQuality?> _buildFilterItem(
      String label, MatchQuality? value) {
    final isSelected = _filterQuality == value;
    return PopupMenuItem<MatchQuality?>(
      value: value,
      child: Row(
        children: [
          if (isSelected)
            const Icon(Icons.check, size: 16, color: AppTheme.accentPrimary)
          else
            const SizedBox(width: 16),
          const SizedBox(width: 8),
          Text(label,
              style: TextStyle(
                color: isSelected
                    ? AppTheme.accentPrimary
                    : AppTheme.textPrimary,
                fontSize: 13,
              )),
        ],
      ),
    );
  }

  Widget _buildStatsHeader(
      SearchProvider provider, List<FaceMatch> allMatches) {
    final highCount =
        allMatches.where((m) => m.quality == MatchQuality.high).length;
    final mediumCount =
        allMatches.where((m) => m.quality == MatchQuality.medium).length;
    final lowCount =
        allMatches.where((m) => m.quality == MatchQuality.low).length;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Résumé
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${allMatches.length} photo${allMatches.length > 1 ? 's' : ''} trouvée${allMatches.length > 1 ? 's' : ''}',
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                      Text(
                        'sur ${provider.searchState.totalPhotos} analysées',
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppTheme.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                // Photo de référence miniature
                if (provider.referencePath != null)
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: AppTheme.accentPrimary.withValues(alpha: 0.5),
                        width: 2,
                      ),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: Image.file(
                        File(provider.referencePath!),
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            // Pills de confiance
            Row(
              children: [
                _ConfidencePill(
                    count: highCount,
                    label: 'Élevée',
                    color: AppTheme.accentSuccess),
                const SizedBox(width: 8),
                _ConfidencePill(
                    count: mediumCount,
                    label: 'Moyenne',
                    color: AppTheme.accentWarning),
                const SizedBox(width: 8),
                _ConfidencePill(
                    count: lowCount,
                    label: 'Faible',
                    color: AppTheme.accentError),
              ],
            ),
            const SizedBox(height: 20),
            Divider(color: AppTheme.dividerColor, height: 1),
            const SizedBox(height: 4),
          ],
        ),
      ),
    );
  }

  Widget _buildResultsGrid(List<FaceMatch> matches) {
    return GridView.builder(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        crossAxisSpacing: 8,
        mainAxisSpacing: 8,
        childAspectRatio: 0.85,
      ),
      itemCount: matches.length,
      itemBuilder: (context, index) {
        return _buildMatchCard(context, matches[index], index);
      },
    );
  }

  Widget _buildMatchCard(BuildContext context, FaceMatch match, int index) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: Duration(milliseconds: 300 + index * 30),
      curve: Curves.easeOut,
      builder: (_, value, child) => Opacity(
        opacity: value,
        child: Transform.translate(
          offset: Offset(0, 20 * (1 - value)),
          child: child,
        ),
      ),
      child: GestureDetector(
        onTap: () => _openPreview(context, match),
        child: Container(
          decoration: BoxDecoration(
            color: AppTheme.bgCard,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: _qualityColor(match.quality).withValues(alpha: 0.3),
              width: 1.5,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            fit: StackFit.expand,
            children: [
              // Miniature de la photo
              if (match.thumbnail != null)
                Image.memory(
                  match.thumbnail!,
                  fit: BoxFit.cover,
                )
              else
                _buildThumbnailFallback(match),
              // Dégradé bas
              Positioned(
                bottom: 0,
                left: 0,
                right: 0,
                child: Container(
                  height: 50,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.bottomCenter,
                      end: Alignment.topCenter,
                      colors: [
                        Colors.black.withValues(alpha: 0.8),
                        Colors.transparent,
                      ],
                    ),
                  ),
                ),
              ),
              // Badge confiance
              Positioned(
                bottom: 6,
                left: 6,
                child: ConfidenceBadge(confidence: match.confidence),
              ),
              // Icône qualité
              Positioned(
                top: 6,
                right: 6,
                child: Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.5),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    _qualityIcon(match.quality),
                    size: 12,
                    color: _qualityColor(match.quality),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildThumbnailFallback(FaceMatch match) {
    return Container(
      color: AppTheme.bgCardElevated,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.image_not_supported_outlined,
            color: AppTheme.textMuted,
            size: 24,
          ),
          const SizedBox(height: 4),
          Text(
            '${match.confidence.toStringAsFixed(0)}%',
            style: const TextStyle(
              fontSize: 11,
              color: AppTheme.textMuted,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState(SearchProvider provider) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(48),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                color: AppTheme.bgCard,
                shape: BoxShape.circle,
                border: Border.all(color: AppTheme.borderColor),
              ),
              child: const Icon(
                Icons.search_off,
                size: 36,
                color: AppTheme.textMuted,
              ),
            ),
            const SizedBox(height: 24),
            const Text(
              'Aucune correspondance',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: AppTheme.textPrimary,
              ),
            ),
            const SizedBox(height: 10),
            const Text(
              'Cette personne n\'a pas été retrouvée dans votre galerie, '
              'ou le seuil de correspondance est trop strict.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                color: AppTheme.textMuted,
                height: 1.6,
              ),
            ),
            const SizedBox(height: 32),
            GradientButton(
              label: 'Nouvelle recherche',
              icon: Icons.refresh,
              onPressed: () {
                provider.reset();
                Navigator.popUntil(context, (r) => r.isFirst);
              },
            ),
          ],
        ),
      ),
    );
  }

  /// État vide affiché quand le filtre actif ne laisse passer aucun résultat
  /// alors que la recherche en a trouvé.
  Widget _buildFilteredEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(48),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                color: AppTheme.bgCard,
                shape: BoxShape.circle,
                border: Border.all(color: AppTheme.borderColor),
              ),
              child: const Icon(
                Icons.filter_list_off,
                size: 36,
                color: AppTheme.textMuted,
              ),
            ),
            const SizedBox(height: 24),
            const Text(
              'Aucun résultat pour ce filtre',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: AppTheme.textPrimary,
              ),
            ),
            const SizedBox(height: 10),
            const Text(
              'Des correspondances ont été trouvées, mais aucune ne '
              'correspond au niveau de confiance sélectionné.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                color: AppTheme.textMuted,
                height: 1.6,
              ),
            ),
            const SizedBox(height: 32),
            GradientButton(
              label: 'Afficher tous les résultats',
              icon: Icons.filter_list,
              onPressed: () => setState(() => _filterQuality = null),
            ),
          ],
        ),
      ),
    );
  }

  void _openPreview(BuildContext context, FaceMatch match) {
    Navigator.push(
      context,
      PageRouteBuilder(
        pageBuilder: (_, __, ___) => _PhotoPreviewScreen(match: match),
        transitionsBuilder: (_, anim, __, child) =>
            FadeTransition(opacity: anim, child: child),
      ),
    );
  }

  Color _qualityColor(MatchQuality quality) {
    switch (quality) {
      case MatchQuality.high:
        return AppTheme.accentSuccess;
      case MatchQuality.medium:
        return AppTheme.accentWarning;
      case MatchQuality.low:
        return AppTheme.accentError;
    }
  }

  IconData _qualityIcon(MatchQuality quality) {
    switch (quality) {
      case MatchQuality.high:
        return Icons.star;
      case MatchQuality.medium:
        return Icons.star_half;
      case MatchQuality.low:
        return Icons.star_border;
    }
  }
}

/// Écran de prévisualisation d'une photo en plein écran
class _PhotoPreviewScreen extends StatelessWidget {
  final FaceMatch match;

  const _PhotoPreviewScreen({required this.match});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        leading: IconButton(
          icon: const Icon(Icons.close, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'Confiance : ${match.confidence.toStringAsFixed(1)}%',
          style: const TextStyle(color: Colors.white, fontSize: 16),
        ),
        actions: [
          if (match.filePath != null)
            IconButton(
              icon: const Icon(Icons.open_in_new, color: Colors.white),
              tooltip: 'Ouvrir dans la galerie',
              onPressed: () {
                // Implémentation : ouvrir avec le gestionnaire de fichiers
              },
            ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: InteractiveViewer(
              child: Center(
                child: match.filePath != null
                    ? Image.file(
                        File(match.filePath!),
                        fit: BoxFit.contain,
                      )
                    : match.thumbnail != null
                        ? Image.memory(match.thumbnail!, fit: BoxFit.contain)
                        : const Icon(Icons.broken_image,
                            color: Colors.white, size: 48),
              ),
            ),
          ),
          // Infos bas
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.black,
              border: Border(
                top: BorderSide(color: Colors.white.withValues(alpha: 0.1)),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _InfoItem(
                    label: 'Similarité',
                    value: '${match.confidence.toStringAsFixed(1)}%'),
                _InfoItem(
                    label: 'Distance',
                    value: match.distance.toStringAsFixed(3)),
                _InfoItem(
                    label: 'Qualité',
                    value: _qualityLabel(match.quality)),
                if (match.dateCreated != null)
                  _InfoItem(
                    label: 'Date',
                    value:
                        '${match.dateCreated!.day}/${match.dateCreated!.month}/${match.dateCreated!.year}',
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _qualityLabel(MatchQuality q) {
    switch (q) {
      case MatchQuality.high:
        return 'Élevée';
      case MatchQuality.medium:
        return 'Moyenne';
      case MatchQuality.low:
        return 'Faible';
    }
  }
}

class _InfoItem extends StatelessWidget {
  final String label;
  final String value;

  const _InfoItem({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          value,
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: Colors.white,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: TextStyle(
            fontSize: 11,
            color: Colors.white.withValues(alpha: 0.5),
          ),
        ),
      ],
    );
  }
}

class _ConfidencePill extends StatelessWidget {
  final int count;
  final String label;
  final Color color;

  const _ConfidencePill({
    required this.count,
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 5),
          Text(
            '$count $label',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
