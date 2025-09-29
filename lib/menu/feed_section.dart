part of menu_screen;

const List<String> _kReactionOrder = ['like', 'love', 'care', 'wow', 'haha', 'sad', 'angry'];

const Map<String, _ReactionVisual> _kReactionVisuals = {
  'like': _ReactionVisual(Icons.thumb_up_alt_rounded, Color(0xFF4C8BF5), 'reaction_like'),
  'love': _ReactionVisual(Icons.favorite_rounded, Color(0xFFFF5C8A), 'reaction_love'),
  'care': _ReactionVisual(Icons.emoji_emotions_rounded, Color(0xFFFFB74D), 'reaction_care'),
  'wow': _ReactionVisual(Icons.auto_awesome_rounded, Color(0xFF7E57C2), 'reaction_wow'),
  'haha': _ReactionVisual(Icons.mood_rounded, Color(0xFFFFD54F), 'reaction_haha'),
  'sad': _ReactionVisual(Icons.sentiment_dissatisfied_rounded, Color(0xFF4FC3F7), 'reaction_sad'),
  'angry': _ReactionVisual(Icons.sentiment_very_dissatisfied_rounded, Color(0xFFF06292), 'reaction_angry'),
};

_ReactionVisual _visualForReaction(String type) =>
    _kReactionVisuals[type] ?? _kReactionVisuals['like']!;

String _reactionLabel(BuildContext context, String type) =>
    I18n.t(context, _visualForReaction(type).labelKey);

int _totalReactions(Map<String, int>? counts) {
  if (counts == null || counts.isEmpty) return 0;
  return counts.values.fold<int>(0, (sum, value) => sum + value);
}

List<MapEntry<String, int>> _topReactions(Map<String, int> counts) {
  final filtered = counts.entries.where((e) => e.value > 0).toList();
  filtered.sort((a, b) {
    final orderA = _kReactionOrder.contains(a.key) ? _kReactionOrder.indexOf(a.key) : _kReactionOrder.length;
    final orderB = _kReactionOrder.contains(b.key) ? _kReactionOrder.indexOf(b.key) : _kReactionOrder.length;
    final orderCompare = orderA.compareTo(orderB);
    if (a.value == b.value) {
      return orderCompare;
    }
    return b.value.compareTo(a.value);
  });
  return filtered;
}

Map<String, int> _countsFromDynamic(dynamic raw) {
  final result = <String, int>{};
  if (raw is Map) {
    for (final entry in raw.entries) {
      final key = entry.key?.toString();
      final value = entry.value;
      if (key == null) continue;
      if (value is num) {
        result[key] = value.toInt();
      }
    }
  }
  return result;
}

class _ReactionVisual {
  const _ReactionVisual(this.icon, this.color, this.labelKey);

  final IconData icon;
  final Color color;
  final String labelKey;
}

mixin _FeedSection on State<MenuScreen> {
  /// Feed state with PHP-backed reactions, comments, and glass UI.
  final List<Map<String, dynamic>> _posts = [];
  bool _loadingPosts = false;
  final Map<int, Map<String, int>> _reactionCounts = {};
  final Map<int, String?> _userReactions = {};
  final Map<int, int> _commentCounts = {};
  final ScrollController _feedCtrl = ScrollController();

  void initFeed() {
    _fetchPosts();
  }

  void disposeFeed() {
    _feedCtrl.dispose();
  }

  List<Widget> buildHomeActions(BuildContext context) {
    final iconColor = Theme.of(context).colorScheme.onSurface;
    Widget circle(IconData icon, {VoidCallback? onTap}) => Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
              child: Material(
                color: Colors.white.withOpacity(0.08),
                child: InkWell(
                  onTap: onTap,
                  borderRadius: BorderRadius.circular(18),
                  child: Padding(
                    padding: const EdgeInsets.all(10),
                    child: Icon(icon, size: 18, color: iconColor),
                  ),
                ),
              ),
            ),
          ),
        );
    return [
      circle(Icons.add_box_outlined, onTap: () => _toast(context, I18n.t(context, 'create'))),
      circle(Icons.search, onTap: () => _toast(context, I18n.t(context, 'search'))),
      circle(Icons.message_outlined, onTap: () => _toast(context, I18n.t(context, 'messages'))),
      const SizedBox(width: 6),
    ];
  }

  Widget _buildFeed(BuildContext context, ThemeData theme) {
    final width = MediaQuery.of(context).size.width;
    final isCompact = width < 700;

    final children = <Widget>[
      if (!isCompact) _homeTopBar(context),
      const SizedBox(height: 8),
      _homeComposer(context),
      const Divider(height: 24),
      if (_loadingPosts)
        ...List.generate(4, (_) => const SkeletonPostCard()).expand((w) => [w, const SizedBox(height: 12)]),
      if (!_loadingPosts && _posts.isEmpty)
        Padding(
          padding: const EdgeInsets.all(24),
          child: Center(child: Text('Nu exista', style: theme.textTheme.bodyMedium)),
        ),
      if (!_loadingPosts && _posts.isNotEmpty)
        ..._posts.map((p) => Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: _postCard(context, p),
            )),
    ];

    return RefreshIndicator(
      onRefresh: _fetchPosts,
      child: ListView(
        controller: _feedCtrl,
        padding: EdgeInsets.zero,
        physics: const AlwaysScrollableScrollPhysics(),
        children: children,
      ),
    );
  }

  void _toast(BuildContext context, String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), duration: const Duration(milliseconds: 900)),
    );
  }

  Widget _homeTopBar(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Row(
        children: [
          Text('Aplicatie', style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
          const Spacer(),
          ...buildHomeActions(context),
        ],
      ),
    );
  }

  Widget _homeComposer(BuildContext context) {
    final theme = Theme.of(context);

    Widget composerChip(String label, IconData icon) {
      return GestureDetector(
        onTap: () => _toast(context, label),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.08),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: Colors.white.withOpacity(0.12)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 16, color: theme.colorScheme.primary),
              const SizedBox(width: 6),
              Text(label, style: theme.textTheme.labelMedium),
            ],
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: FutureBuilder<_ComposerAvatar>(
        future: _loadAvatarForComposer(),
        builder: (context, snap) {
          final data = snap.data;
          return ClipRRect(
            borderRadius: BorderRadius.circular(24),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      theme.colorScheme.surface.withOpacity(0.88),
                      theme.colorScheme.surface.withOpacity(0.62),
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: theme.colorScheme.primary.withOpacity(0.08)),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        FramedAvatar(
                          image: data?.img,
                          name: data?.initials ?? '🙂',
                          radius: 18,
                          frameStyle: data?.frame ?? 'none',
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: GestureDetector(
                            onTap: () => _openCreatePost(context),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                              decoration: BoxDecoration(
                                color: Colors.white.withOpacity(0.08),
                                borderRadius: BorderRadius.circular(18),
                                border: Border.all(color: Colors.white.withOpacity(0.12)),
                              ),
                              child: Text(
                                I18n.t(context, 'whats_on_your_mind'),
                                style: theme.textTheme.bodyMedium?.copyWith(color: theme.hintColor),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Container(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [
                                theme.colorScheme.primary,
                                theme.colorScheme.primary.withOpacity(0.75),
                              ],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: IconButton(
                            onPressed: () => _openCreatePost(context),
                            icon: const Icon(Icons.image_outlined, color: Colors.white),
                            splashRadius: 22,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        composerChip(I18n.t(context, 'feeling_activity'), Icons.auto_awesome),
                        composerChip(I18n.t(context, 'tag_friends'), Icons.people_alt_outlined),
                        composerChip(I18n.t(context, 'check_in'), Icons.place_outlined),
                        composerChip(I18n.t(context, 'go_live'), Icons.videocam_outlined),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _fetchPosts() async {
    if (!mounted) return;
    setState(() => _loadingPosts = true);
    try {
      final api = ApiService();
      final list = await api.getPosts(limit: 20, offset: 0);
      if (!mounted) return;
      setState(() {
        _posts
          ..clear()
          ..addAll(list);
        _loadingPosts = false;
      });
      for (final p in list) {
        final pid = (p['id'] as num?)?.toInt();
        if (pid != null) {
          unawaited(_refreshReactionsFor(pid));
          unawaited(_ensureCommentsCount(pid));
        }
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _loadingPosts = false);
      _toast(context, 'Nu s-au putut încărca postările');
    }
  }

  Future<void> _openCreatePost(BuildContext context, {Map<String, dynamic>? existing}) async {
    final sp = await SharedPreferences.getInstance();
    final token = sp.getString('auth_token');
    if (token == null) {
      _toast(context, I18n.t(context, 'not_authenticated'));
      return;
    }
    final isEdit = existing != null;
    final controller = TextEditingController(text: (existing?['content'] as String?) ?? '');
    final theme = Theme.of(context);
    XFile? pickedImage;

    final gradients = <List<Color>>[
      [const Color(0xFF4A00E0), const Color(0xFF8E2DE2)],
      [const Color(0xFF00B4DB), const Color(0xFF0083B0)],
      [const Color(0xFFFF512F), const Color(0xFFF09819)],
      [const Color(0xFF11998E), const Color(0xFF38EF7D)],
      [const Color(0xFF4568DC), const Color(0xFFB06AB3)],
    ];
    final feelings = <String>['Inspired', 'Celebrating', 'Chill', 'Focused'];
    final activities = <String>['Working remotely', 'Traveling', 'Gaming session', 'Coffee break'];
    int? selectedGradient;
    String? selectedFeeling;
    String? selectedActivity;

    final result = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final bottom = MediaQuery.of(ctx).viewInsets.bottom;
        return Padding(
          padding: EdgeInsets.only(bottom: bottom),
          child: StatefulBuilder(builder: (ctx2, setSheetState) {
            final canPublish = controller.text.trim().isNotEmpty;
            return ClipRRect(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        theme.colorScheme.surface.withOpacity(0.95),
                        theme.colorScheme.surface.withOpacity(0.8),
                      ],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    border: Border.all(color: theme.colorScheme.primary.withOpacity(0.08)),
                  ),
                  padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
                  child: SafeArea(
                    top: false,
                    child: SingleChildScrollView(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Center(
                            child: Container(
                              width: 46,
                              height: 4,
                              decoration: BoxDecoration(
                                color: Colors.white.withOpacity(0.24),
                                borderRadius: BorderRadius.circular(2),
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),
                          Row(
                            children: [
                              Expanded(
                                child: Center(
                                  child: Text(
                                    isEdit ? I18n.t(context, 'edit_post') : I18n.t(context, 'create_post'),
                                    style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                                  ),
                                ),
                              ),
                              IconButton(
                                tooltip: I18n.t(context, 'close'),
                                onPressed: () => Navigator.pop(ctx, false),
                                icon: const Icon(Icons.close),
                              )
                            ],
                          ),
                          const SizedBox(height: 16),
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            decoration: BoxDecoration(
                              gradient: selectedGradient != null
                                  ? LinearGradient(
                                      colors: gradients[selectedGradient!],
                                      begin: Alignment.topLeft,
                                      end: Alignment.bottomRight,
                                    )
                                  : null,
                              color: selectedGradient == null
                                  ? theme.colorScheme.surfaceVariant.withOpacity(0.35)
                                  : null,
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(color: Colors.white.withOpacity(0.12)),
                            ),
                            child: TextField(
                              controller: controller,
                              onChanged: (_) => setSheetState(() {}),
                              maxLines: 6,
                              minLines: 3,
                              style: (selectedGradient != null)
                                  ? theme.textTheme.bodyLarge?.copyWith(color: Colors.white)
                                  : theme.textTheme.bodyLarge,
                              decoration: InputDecoration(
                                hintText: I18n.t(context, 'share_something'),
                                border: InputBorder.none,
                                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),
                          Text('Background vibe', style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600)),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 12,
                            children: List.generate(gradients.length, (index) {
                              final colors = gradients[index];
                              final selected = selectedGradient == index;
                              return GestureDetector(
                                onTap: () => setSheetState(() {
                                  selectedGradient = selected ? null : index;
                                }),
                                child: Container(
                                  width: 36,
                                  height: 36,
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(colors: colors, begin: Alignment.topLeft, end: Alignment.bottomRight),
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: selected ? theme.colorScheme.primary : Colors.white54,
                                      width: selected ? 2.4 : 1.2,
                                    ),
                                    boxShadow: selected
                                        ? [
                                            BoxShadow(
                                              color: theme.colorScheme.primary.withOpacity(0.4),
                                              blurRadius: 10,
                                              offset: const Offset(0, 4),
                                            ),
                                          ]
                                        : null,
                                  ),
                                  child: selected
                                      ? const Icon(Icons.check, size: 18, color: Colors.white)
                                      : null,
                                ),
                              );
                            }),
                          ),
                          const SizedBox(height: 18),
                          Text('Mood highlight', style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600)),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            children: feelings.map((feeling) {
                              final selected = selectedFeeling == feeling;
                              return ChoiceChip(
                                label: Text(feeling),
                                selected: selected,
                                onSelected: (value) => setSheetState(() => selectedFeeling = value ? feeling : null),
                                selectedColor: theme.colorScheme.primary.withOpacity(0.25),
                                backgroundColor: Colors.white.withOpacity(0.08),
                                labelStyle: theme.textTheme.labelMedium?.copyWith(
                                  color: selected ? theme.colorScheme.primary : theme.hintColor,
                                ),
                                side: BorderSide(color: selected ? theme.colorScheme.primary : Colors.white24),
                              );
                            }).toList(),
                          ),
                          const SizedBox(height: 18),
                          Text('Activity', style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600)),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            children: activities.map((activity) {
                              final selected = selectedActivity == activity;
                              return ChoiceChip(
                                label: Text(activity),
                                selected: selected,
                                onSelected: (value) => setSheetState(() => selectedActivity = value ? activity : null),
                                selectedColor: theme.colorScheme.secondary.withOpacity(0.25),
                                backgroundColor: Colors.white.withOpacity(0.08),
                                labelStyle: theme.textTheme.labelMedium?.copyWith(
                                  color: selected ? theme.colorScheme.secondary : theme.hintColor,
                                ),
                                side: BorderSide(color: selected ? theme.colorScheme.secondary : Colors.white24),
                              );
                            }).toList(),
                          ),
                          if (pickedImage != null) ...[
                            const SizedBox(height: 16),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(16),
                              child: FutureBuilder<Uint8List>(
                                future: pickedImage!.readAsBytes(),
                                builder: (context, snap) {
                                  if (!snap.hasData) {
                                    return const SizedBox(
                                      height: 160,
                                      child: Center(child: CircularProgressIndicator()),
                                    );
                                  }
                                  return Image.memory(snap.data!, height: 160, fit: BoxFit.cover);
                                },
                              ),
                            ),
                          ],
                          const SizedBox(height: 18),
                          Row(
                            children: [
                              FilledButton.icon(
                                onPressed: () async {
                                  final file = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 80);
                                  if (file != null) {
                                    setSheetState(() => pickedImage = file);
                                  }
                                },
                                icon: const Icon(Icons.image),
                                label: Text(I18n.t(context, 'add_image')),
                              ),
                              const SizedBox(width: 12),
                              OutlinedButton.icon(
                                onPressed: selectedGradient != null
                                    ? () => setSheetState(() => selectedGradient = null)
                                    : null,
                                icon: const Icon(Icons.layers_clear),
                                label: const Text('Reset vibe'),
                              ),
                              const Spacer(),
                              FilledButton(
                                onPressed: canPublish ? () => Navigator.pop(ctx, true) : null,
                                child: Text(isEdit ? I18n.t(context, 'save') : I18n.t(context, 'publish')),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            );
          }),
        );
      },
    );

    if (result != true) {
      controller.dispose();
      return;
    }

    try {
      var content = controller.text.trim();
      if (content.isEmpty) return;
      final meta = <String>[];
      if (selectedFeeling != null) meta.add('Mood: $selectedFeeling');
      if (selectedActivity != null) meta.add('Activity: $selectedActivity');
      if (selectedGradient != null) meta.add('Vibe palette #${selectedGradient! + 1}');
      if (meta.isNotEmpty) {
        content = [
          content,
          meta.map((m) => '• $m').join('\n'),
        ].where((section) => section.trim().isNotEmpty).join('\n\n');
      }
      if (pickedImage != null) {
        if (kIsWeb) {
          final bytes = await pickedImage!.readAsBytes();
          await ApiService().createPostWithImageBytes(
            token,
            content,
            bytes,
            filename: pickedImage!.name.isNotEmpty ? pickedImage!.name : 'upload.jpg',
          );
        } else {
          await ApiService().createPostWithImage(
            token,
            content,
            pickedImage!.path,
            filename: pickedImage!.name,
          );
        }
      } else {
        await ApiService().createPost(token, content);
      }
      await _fetchPosts();
      _toast(context, I18n.t(context, 'post_published'));
      HapticFeedback.mediumImpact();
    } catch (e) {
      _toast(context, '${I18n.t(context, 'save_failed')}: $e');
    } finally {
      controller.dispose();
    }
  }

  String _normalizeUploadUrl(String? url) {
    if (url == null || url.isEmpty) return '';
    if (url.startsWith('http')) return url;
    return ApiService.uploadBaseUrl + url;
  }

  Widget _postCard(BuildContext context, Map<String, dynamic> post) {
    final theme = Theme.of(context);
    final postId = (post['id'] as num?)?.toInt() ?? 0;
    final storedCounts = _reactionCounts[postId];
    final counts = storedCounts != null
        ? Map<String, int>.from(storedCounts)
        : _countsFromDynamic(post['reactions']);
    counts.putIfAbsent('like', () => post['likes'] is num ? (post['likes'] as num).toInt() : 0);
    final totalReactions = _totalReactions(counts);
    final userReaction = _userReactions[postId];
    final commentCount = _commentCounts[postId] ?? (post['comments_count'] as int? ?? 0);

    return ClipRRect(
      borderRadius: BorderRadius.circular(28),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
        child: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                theme.colorScheme.surface.withOpacity(0.92),
                theme.colorScheme.surfaceVariant.withOpacity(0.7),
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: Colors.white.withOpacity(0.08)),
            boxShadow: [
              BoxShadow(color: Colors.black.withOpacity(0.12), blurRadius: 26, offset: const Offset(0, 14)),
            ],
          ),
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _postHeader(context, post),
              if ((post['content'] as String?)?.isNotEmpty == true) ...[
                const SizedBox(height: 12),
                Text(
                  post['content'] as String,
                  style: theme.textTheme.bodyMedium?.copyWith(height: 1.45),
                ),
              ],
              if ((post['image_url'] as String?)?.isNotEmpty == true) ...[
                const SizedBox(height: 14),
                _postMedia(context, post['image_url'] as String),
              ],
              if (totalReactions > 0) ...[
                const SizedBox(height: 16),
                _ReactionSummary(counts: counts, total: totalReactions),
              ],
              const SizedBox(height: 16),
              _postFooter(
                context,
                postId: postId,
                userReaction: userReaction,
                totalReactions: totalReactions,
                commentCount: commentCount,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _postHeader(BuildContext context, Map<String, dynamic> post) {
    final theme = Theme.of(context);
    final user = post['user'] as Map<String, dynamic>?;
    final name = (user?['name'] as String?) ?? 'Utilizator';
    final avatar = (user?['avatar'] as String?) ?? '';
    final initials = name.isNotEmpty ? name[0] : 'U';
    final frame = (user?['frame'] as String?) ?? 'none';
    final createdAt = post['created_at'] as String?;
    final visibility = post['visibility'] as String? ?? 'public';
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        FramedAvatar(
          image: avatar.isNotEmpty ? NetworkImage(_normalizeUploadUrl(avatar)) : null,
          name: name,
          radius: 20,
          frameStyle: frame,
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(name, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
              const SizedBox(height: 2),
              Row(
                children: [
                  Text(_timeAgo(createdAt), style: theme.textTheme.bodySmall?.copyWith(color: theme.hintColor)),
                  const SizedBox(width: 6),
                  Icon(_visibilityIcon(visibility), size: 14, color: theme.hintColor),
                ],
              ),
            ],
          ),
        ),
        IconButton(
          icon: const Icon(Icons.more_horiz),
          onPressed: () => _toast(context, I18n.t(context, 'coming_soon')),
        )
      ],
    );
  }

  Widget _postMedia(BuildContext context, String url) {
    final normalized = _normalizeUploadUrl(url);
    return GestureDetector(
      onTap: () => _openImageViewer(context, normalized),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Image.network(
          normalized,
          fit: BoxFit.cover,
          loadingBuilder: (context, child, progress) {
            if (progress == null) return child;
            return SizedBox(
              height: 200,
              child: Center(
                child: CircularProgressIndicator(value: progress.expectedTotalBytes != null
                    ? progress.cumulativeBytesLoaded / progress.expectedTotalBytes!
                    : null),
              ),
            );
          },
          errorBuilder: (_, __, ___) => Container(
            height: 200,
            color: Colors.black12,
            alignment: Alignment.center,
            child: const Icon(Icons.broken_image, size: 32),
          ),
        ),
      ),
    );
  }

  Widget _postFooter(
    BuildContext context, {
    required int postId,
    required String? userReaction,
    required int totalReactions,
    required int commentCount,
  }) {
    final theme = Theme.of(context);
    final visual = _visualForReaction(userReaction ?? 'like');
    final isActive = userReaction != null;
    return Row(
      children: [
        _ReactionPill(
          leading: Icon(visual.icon, size: 18, color: isActive ? visual.color : theme.hintColor),
          label: isActive ? _reactionLabel(context, userReaction!) : I18n.t(context, 'like'),
          count: totalReactions,
          color: isActive ? visual.color : null,
          active: isActive,
          onTap: () => _toggleReaction(context, postId, userReaction ?? 'like'),
          onLongPress: () => _openReactionPicker(context, postId),
        ),
        const SizedBox(width: 12),
        _ReactionPill(
          leading: Icon(Icons.mode_comment_outlined, size: 18, color: theme.hintColor),
          label: I18n.t(context, 'comment'),
          count: commentCount,
          color: null,
          onTap: () => _openComments(context, postId),
        ),
        const Spacer(),
        _GlassIconButton(
          icon: Icons.ios_share,
          label: I18n.t(context, 'share'),
          onTap: () => _toast(context, I18n.t(context, 'coming_soon')),
        ),
      ],
    );
  }

  Future<void> _openComments(BuildContext context, int postId) async {
    final sp = await SharedPreferences.getInstance();
    final token = sp.getString('auth_token');
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final bottom = MediaQuery.of(ctx).viewInsets.bottom;
        return Padding(
          padding: EdgeInsets.only(bottom: bottom),
          child: _CommentsSheet(
            postId: postId,
            token: token,
            onCountChanged: (count) {
              if (!mounted) return;
              setState(() => _commentCounts[postId] = count);
            },
            normalizeUrl: _normalizeUploadUrl,
            timeAgo: _timeAgo,
          ),
        );
      },
    );
  }

  Future<void> _toggleReaction(BuildContext context, int postId, String reactionType) async {
    final sp = await SharedPreferences.getInstance();
    final token = sp.getString('auth_token');
    if (token == null) {
      _toast(context, I18n.t(context, 'not_authenticated'));
      return;
    }
    try {
      await ApiService().reactToPost(token, postId, type: reactionType);
      await _refreshReactionsFor(postId);
    } catch (e) {
      _toast(context, 'Eroare: $e');
    }
  }

  Future<void> _openReactionPicker(BuildContext context, int postId) async {
    final selected = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final theme = Theme.of(ctx);
        return Padding(
          padding: const EdgeInsets.all(16),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(26),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      theme.colorScheme.surface.withOpacity(0.95),
                      theme.colorScheme.surfaceVariant.withOpacity(0.78),
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  border: Border.all(color: Colors.white.withOpacity(0.12)),
                ),
                child: SafeArea(
                  top: false,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        I18n.t(ctx, 'choose_reaction'),
                        style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 16),
                      Wrap(
                        spacing: 12,
                        runSpacing: 12,
                        children: [
                          for (final type in _kReactionOrder)
                            _ReactionChoice(
                              visual: _visualForReaction(type),
                              label: _reactionLabel(ctx, type),
                              onTap: () => Navigator.of(ctx).pop(type),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
    if (selected != null) {
      await _toggleReaction(context, postId, selected);
    }
  }

  Future<void> _ensureCommentsCount(int postId) async {
    if (_commentCounts.containsKey(postId)) return;
    try {
      final list = await ApiService().getComments(postId);
      if (!mounted) return;
      setState(() => _commentCounts[postId] = list.length);
    } catch (_) {}
  }

  Future<void> _refreshReactionsFor(int postId) async {
    try {
      final data = await ApiService().getReactions(postId);
      final parsed = _countsFromDynamic(data['counts']);
      if (!mounted) return;
      setState(() {
        _reactionCounts[postId] = parsed;
        _userReactions[postId] = data['user_reaction'] as String?;
      });
    } catch (_) {}
  }

  IconData _visibilityIcon(String value) {
    switch (value) {
      case 'friends':
        return Icons.group;
      case 'private':
        return Icons.lock;
      default:
        return Icons.public;
    }
  }

  String _timeAgo(String? iso) {
    if (iso == null || iso.isEmpty) return '';
    try {
      final dt = DateTime.tryParse(iso)?.toLocal();
      if (dt == null) return '';
      final diff = DateTime.now().difference(dt);
      if (diff.inMinutes < 1) return 'acum câteva sec.';
      if (diff.inMinutes < 60) return 'acum ${diff.inMinutes} min';
      if (diff.inHours < 24) return 'acum ${diff.inHours} h';
      if (diff.inDays < 7) return 'acum ${diff.inDays} z';
      return '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';
    } catch (_) {
      return '';
    }
  }

  Future<_ComposerAvatar> _loadAvatarForComposer() async {
    final sp = await SharedPreferences.getInstance();
    final name = sp.getString('profile_name') ?? 'U';
    final frame = sp.getString('profile_avatar_frame') ?? 'none';
    final avatarUrl = sp.getString('profile_avatar_url');
    ImageProvider? image;
    if (avatarUrl != null && avatarUrl.isNotEmpty) {
      image = NetworkImage(_normalizeUploadUrl(avatarUrl));
    }
    return _ComposerAvatar(image, name.isNotEmpty ? name[0] : 'U', frame);
  }

  void _openImageViewer(BuildContext context, String url) {
    showDialog(
      context: context,
      barrierColor: Colors.black.withOpacity(0.65),
      builder: (_) => Dialog(
        insetPadding: const EdgeInsets.all(16),
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: InteractiveViewer(
          minScale: 0.5,
          maxScale: 5,
          child: Image.network(url, fit: BoxFit.contain),
        ),
      ),
    );
  }
}

class _ReactionPill extends StatelessWidget {
  const _ReactionPill({
    required this.leading,
    required this.label,
    required this.count,
    required this.onTap,
    this.onLongPress,
    this.active = false,
    this.color,
    this.dense = false,
  });

  final Widget leading;
  final String label;
  final int count;
  final bool active;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final Color? color;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final effectiveColor = color ?? (active ? theme.colorScheme.primary : theme.hintColor);
    final horizontal = dense ? 12.0 : 14.0;
    final vertical = dense ? 8.0 : 10.0;
    final gradient = color != null
        ? [
            color!.withOpacity(active ? 0.25 : 0.16),
            color!.withOpacity(active ? 0.12 : 0.06),
          ]
        : active
            ? [
                theme.colorScheme.primary.withOpacity(0.2),
                theme.colorScheme.primary.withOpacity(0.08),
              ]
            : [
                Colors.white.withOpacity(0.08),
                Colors.white.withOpacity(0.03),
              ];
    final borderColor = color != null
        ? color!.withOpacity(active ? 0.4 : 0.2)
        : (active
            ? theme.colorScheme.primary.withOpacity(0.4)
            : Colors.white.withOpacity(0.12));
    return GestureDetector(
      onTap: onTap,
      onLongPress: onLongPress,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: EdgeInsets.symmetric(horizontal: horizontal, vertical: vertical),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          gradient: LinearGradient(
            colors: gradient,
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          border: Border.all(color: borderColor),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            leading,
            const SizedBox(width: 6),
            Text(label, style: theme.textTheme.labelMedium?.copyWith(color: effectiveColor)),
            if (count > 0) ...[
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: effectiveColor.withOpacity(active || color != null ? 0.22 : 0.12),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text('$count', style: theme.textTheme.labelSmall?.copyWith(color: effectiveColor)),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _GlassIconButton extends StatelessWidget {
  const _GlassIconButton({required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: Material(
          color: Colors.white.withOpacity(0.08),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(18),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon, size: 18, color: theme.hintColor),
                  const SizedBox(width: 6),
                  Text(label, style: theme.textTheme.labelMedium?.copyWith(color: theme.hintColor)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ReactionSummary extends StatelessWidget {
  const _ReactionSummary({required this.counts, required this.total});

  final Map<String, int> counts;
  final int total;

  @override
  Widget build(BuildContext context) {
    final top = _topReactions(counts);
    if (top.isEmpty || total == 0) return const SizedBox.shrink();
    final items = top.take(3).toList();
    final theme = Theme.of(context);
    return Row(
      children: [
        SizedBox(
          height: 32,
          width: 32 + (items.length - 1) * 18,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              for (var i = 0; i < items.length; i++)
                Positioned(
                  left: i * 18,
                  child: _ReactionBadge(visual: _visualForReaction(items[i].key)),
                ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Text(
          '${I18n.t(context, 'reactions')}: $total',
          style: theme.textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w600),
        ),
      ],
    );
  }
}

class _ReactionBadge extends StatelessWidget {
  const _ReactionBadge({required this.visual});

  final _ReactionVisual visual;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 32,
      height: 32,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: visual.color.withOpacity(0.15),
        border: Border.all(color: visual.color.withOpacity(0.4), width: 1.5),
      ),
      child: Icon(visual.icon, size: 18, color: visual.color),
    );
  }
}

class _ReactionChoice extends StatelessWidget {
  const _ReactionChoice({required this.visual, required this.label, required this.onTap});

  final _ReactionVisual visual;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            gradient: LinearGradient(
              colors: [
                visual.color.withOpacity(0.22),
                visual.color.withOpacity(0.12),
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            border: Border.all(color: visual.color.withOpacity(0.42)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(visual.icon, color: visual.color),
              const SizedBox(width: 8),
              Text(label, style: theme.textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w600)),
            ],
          ),
        ),
      ),
    );
  }
}

class _CommentsSheet extends StatefulWidget {
  const _CommentsSheet({
    required this.postId,
    required this.token,
    required this.onCountChanged,
    required this.normalizeUrl,
    required this.timeAgo,
  });

  final int postId;
  final String? token;
  final ValueChanged<int> onCountChanged;
  final String Function(String?) normalizeUrl;
  final String Function(String?) timeAgo;

  @override
  State<_CommentsSheet> createState() => _CommentsSheetState();
}

class _CommentsSheetState extends State<_CommentsSheet> {
  final TextEditingController _controller = TextEditingController();
  final FocusNode _focusNode = FocusNode();
  final List<Map<String, dynamic>> _comments = [];
  final Map<int, Map<String, int>> _commentReactions = {};
  final Map<int, String?> _userCommentReactions = {};
  final Set<int> _loadingReactions = <int>{};
  bool _loading = true;
  bool _submitting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final list = await ApiService().getComments(widget.postId);
      if (!mounted) return;
      setState(() {
        _comments
          ..clear()
          ..addAll(list);
        _loading = false;
      });
      _prefetchCommentReactions();
      widget.onCountChanged(_comments.length);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = '$e';
        _loading = false;
      });
    }
  }

  Future<void> _submit() async {
    final token = widget.token;
    if (token == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(I18n.t(context, 'not_authenticated'))),
      );
      return;
    }
    final text = _controller.text.trim();
    if (text.isEmpty || _submitting) return;
    setState(() => _submitting = true);
    try {
      final comment = await ApiService().addComment(token, widget.postId, text);
      if (!mounted) return;
      setState(() {
        _comments.insert(0, comment);
        _submitting = false;
        _controller.clear();
      });
      widget.onCountChanged(_comments.length);
      HapticFeedback.lightImpact();
      FocusScope.of(context).unfocus();
    } catch (e) {
      if (!mounted) return;
      setState(() => _submitting = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${I18n.t(context, 'save_failed')}: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final maxHeight = MediaQuery.of(context).size.height * 0.85;
    Widget body;
    if (_loading) {
      body = const Center(child: CircularProgressIndicator());
    } else if (_error != null) {
      body = Center(child: Text(_error!, style: theme.textTheme.bodyMedium));
    } else if (_comments.isEmpty) {
      body = Center(child: Text(I18n.t(context, 'no_comments_yet'), style: theme.textTheme.bodyMedium));
    } else {
      body = ListView.separated(
        padding: EdgeInsets.zero,
        itemBuilder: (context, index) => _commentTile(theme, _comments[index]),
        separatorBuilder: (_, __) => const SizedBox(height: 12),
        itemCount: _comments.length,
      );
    }

    return ClipRRect(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
        child: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                theme.colorScheme.surface.withOpacity(0.96),
                theme.colorScheme.surfaceVariant.withOpacity(0.75),
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            border: Border.all(color: Colors.white.withOpacity(0.08)),
          ),
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
          child: SafeArea(
            top: false,
            child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: maxHeight),
              child: Column(
                children: [
                  Container(
                    width: 46,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.24),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Text(I18n.t(context, 'comment'), style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                      const Spacer(),
                      IconButton(
                        icon: const Icon(Icons.refresh),
                        tooltip: I18n.t(context, 'reload'),
                        onPressed: _load,
                      ),
                      IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: () => Navigator.pop(context),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Expanded(child: body),
                  const SizedBox(height: 12),
                  _composer(theme),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _commentTile(ThemeData theme, Map<String, dynamic> comment) {
    final user = (comment['user'] as Map<String, dynamic>?) ?? const {};
    final name = (user['name'] as String?) ?? 'User';
    final avatarUrl = widget.normalizeUrl(user['avatar'] as String?);
    final frame = (user['frame'] as String?) ?? 'none';
    final content = (comment['content'] as String?) ?? '';
    final createdAt = widget.timeAgo(comment['created_at'] as String?);
    final commentId = (comment['id'] as num?)?.toInt();
    final reactions = commentId != null ? _commentReactions[commentId] ?? _countsFromDynamic(comment['reactions']) : null;
    final total = _totalReactions(reactions);
    final userReaction = commentId != null ? _userCommentReactions[commentId] : null;
    final visual = _visualForReaction(userReaction ?? 'like');
    final isLoading = commentId != null && _loadingReactions.contains(commentId);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            Colors.white.withOpacity(0.08),
            Colors.white.withOpacity(0.03),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white.withOpacity(0.08)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FramedAvatar(
            image: avatarUrl.isNotEmpty ? NetworkImage(avatarUrl) : null,
            name: name,
            radius: 16,
            frameStyle: frame,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(name, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600)),
                    ),
                    Text(createdAt, style: theme.textTheme.bodySmall?.copyWith(color: theme.hintColor)),
                  ],
                ),
                const SizedBox(height: 6),
                Text(content, style: theme.textTheme.bodyMedium),
                const SizedBox(height: 10),
                if (commentId != null)
                  Row(
                    children: [
                      _ReactionPill(
                        leading: isLoading
                            ? SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  valueColor: AlwaysStoppedAnimation<Color>(visual.color),
                                ),
                              )
                            : Icon(
                                visual.icon,
                                size: 16,
                                color: userReaction != null ? visual.color : theme.hintColor,
                              ),
                        label: userReaction != null ? _reactionLabel(context, userReaction) : I18n.t(context, 'like'),
                        count: total,
                        color: userReaction != null ? visual.color : null,
                        active: userReaction != null,
                        dense: true,
                        onTap: () => _toggleCommentReaction(commentId, userReaction ?? 'like'),
                        onLongPress: () => _openCommentReactionPicker(commentId),
                      ),
                      const SizedBox(width: 12),
                      TextButton(
                        onPressed: () => _toastReply(),
                        style: TextButton.styleFrom(
                          foregroundColor: theme.colorScheme.primary,
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                          textStyle: theme.textTheme.labelMedium,
                        ),
                        child: Text(I18n.t(context, 'reply')),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _composer(ThemeData theme) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: Container(
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.08),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: Colors.white.withOpacity(0.1)),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            children: [
              IconButton(
                icon: const Icon(Icons.emoji_emotions_outlined),
                tooltip: I18n.t(context, 'add_emoji'),
                onPressed: () => _insertQuickToken('😊'),
              ),
              IconButton(
                icon: const Icon(Icons.gif_box),
                tooltip: I18n.t(context, 'attach_gif'),
                onPressed: () => _toastUnavailable(),
              ),
              IconButton(
                icon: const Icon(Icons.image_outlined),
                tooltip: I18n.t(context, 'attach_photo'),
                onPressed: () => _toastUnavailable(),
              ),
              Expanded(
                child: TextField(
                  controller: _controller,
                  focusNode: _focusNode,
                  minLines: 1,
                  maxLines: 4,
                  decoration: InputDecoration(
                    hintText: I18n.t(context, 'write_comment'),
                    border: InputBorder.none,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              _submitting
                  ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2))
                  : IconButton(
                      icon: const Icon(Icons.send_rounded),
                      color: theme.colorScheme.primary,
                      onPressed: _submit,
                    ),
            ],
          ),
        ),
      ),
    );
  }

  void _prefetchCommentReactions() {
    for (final comment in _comments) {
      final id = (comment['id'] as num?)?.toInt();
      if (id == null) continue;
      unawaited(_fetchCommentReactions(id));
    }
  }

  Future<void> _fetchCommentReactions(int commentId) async {
    if (_loadingReactions.contains(commentId)) return;
    if (!mounted) return;
    setState(() => _loadingReactions.add(commentId));
    try {
      final data = await ApiService().getCommentReactions(commentId, token: widget.token);
      final counts = _countsFromDynamic(data['counts']);
      if (!mounted) return;
      setState(() {
        _commentReactions[commentId] = counts;
        _userCommentReactions[commentId] = data['user_reaction'] as String?;
        _loadingReactions.remove(commentId);
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loadingReactions.remove(commentId));
    }
  }

  Future<void> _toggleCommentReaction(int commentId, String reactionType) async {
    final token = widget.token;
    if (token == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(I18n.t(context, 'not_authenticated'))),
      );
      return;
    }
    try {
      await ApiService().reactToComment(token, commentId, type: reactionType);
      await _fetchCommentReactions(commentId);
      HapticFeedback.selectionClick();
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${I18n.t(context, 'save_failed')}: $e')),
      );
    }
  }

  Future<void> _openCommentReactionPicker(int commentId) async {
    final selected = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final theme = Theme.of(ctx);
        return Padding(
          padding: const EdgeInsets.all(16),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(26),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      theme.colorScheme.surface.withOpacity(0.95),
                      theme.colorScheme.surfaceVariant.withOpacity(0.78),
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  border: Border.all(color: Colors.white.withOpacity(0.12)),
                ),
                child: SafeArea(
                  top: false,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        I18n.t(ctx, 'choose_reaction'),
                        style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 16),
                      Wrap(
                        spacing: 12,
                        runSpacing: 12,
                        children: [
                          for (final type in _kReactionOrder)
                            _ReactionChoice(
                              visual: _visualForReaction(type),
                              label: _reactionLabel(ctx, type),
                              onTap: () => Navigator.of(ctx).pop(type),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
    if (selected != null) {
      await _toggleCommentReaction(commentId, selected);
    }
  }

  void _insertQuickToken(String value) {
    final text = _controller.text;
    final selection = _controller.selection;
    final insertionIndex = selection.isValid ? selection.baseOffset : text.length;
    final updated = text.replaceRange(insertionIndex, selection.isValid ? selection.extentOffset : insertionIndex, value);
    _controller.value = TextEditingValue(
      text: updated,
      selection: TextSelection.collapsed(offset: insertionIndex + value.length),
    );
  }

  void _toastUnavailable() {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(I18n.t(context, 'coming_soon'))),
    );
  }

  void _toastReply() {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(I18n.t(context, 'coming_soon'))),
    );
  }
}

class _ComposerAvatar {
  const _ComposerAvatar(this.img, this.initials, this.frame);
  final ImageProvider? img;
  final String initials;
  final String frame;
}

class AnimatedLikeIcon extends StatefulWidget {
  const AnimatedLikeIcon({super.key, required this.active});

  final bool active;

  @override
  State<AnimatedLikeIcon> createState() => _AnimatedLikeIconState();
}

class _AnimatedLikeIconState extends State<AnimatedLikeIcon> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
    );
    _scale = Tween<double>(begin: 1.0, end: 1.12).animate(
      CurvedAnimation(
        parent: _controller,
        curve: Curves.easeOutBack,
        reverseCurve: Curves.easeIn,
      ),
    );
  }

  @override
  void didUpdateWidget(covariant AnimatedLikeIcon oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.active != widget.active) {
      _controller.forward(from: 0).then((_) {
        if (mounted) {
          _controller.reverse();
        }
      });
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.active ? Theme.of(context).colorScheme.primary : Theme.of(context).iconTheme.color;
    return ScaleTransition(
      scale: _scale,
      child: Icon(widget.active ? Icons.thumb_up_alt : Icons.thumb_up_alt_outlined, size: 18, color: color),
    );
  }
}
