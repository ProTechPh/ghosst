import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../premium.dart';
import '../services/worker_backend.dart';
import '../social_shell.dart';
import '../theme.dart';
import 'package:cached_network_image/cached_network_image.dart';

class AdminScreen extends StatefulWidget {
  const AdminScreen({super.key, this.onAnnouncementSent});

  /// Lets the shell refresh its banner right after a post or a take-down.
  final VoidCallback? onAnnouncementSent;

  @override
  State<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends State<AdminScreen> {
  List<Product> products = [];

  /// Key stock across all products (the `keys` collection is admins-only),
  /// so each key product can show what's available vs already claimed.
  List<StockEntry> keys = [];

  /// Users muted in world chat — ang unmute path ay dito, hindi sa long-press
  /// (nawawala ang messages pagkatapos ng 24h cleanup).
  List<MutedUser> mutedUsers = [];
  List<Map<String, dynamic>> moderators = [];

  /// Banned words para sa auto-moderation (server-side, PHP cron).
  List<BannedWord> bannedWords = [];
  final bannedWordInput = TextEditingController();

  /// Block links ba sa chat (auto-mute kapag may link).
  bool blockLinks = false;
  String _tab = 'overview';
  final muteHoursInput = TextEditingController();

  bool loading = true;
  bool busy = false;
  String message = '';

  /// Manual announcement: pushed to every subscribed device and shown as a
  /// banner for 7 days.
  final announcementTitle = TextEditingController();
  final announcementBody = TextEditingController();

  /// The announcements still live in the app (same list the banner and the
  /// history read), newest first — ang take-down dito nangyayari.
  List<Announcement> announcements = const [];

  /// The "New product" form stays collapsed behind its toggle button so the
  /// panel doesn't run into one long wall of fields.
  bool showNewForm = false;

  final productName = TextEditingController();
  final productCost = TextEditingController();
  final productDesc = TextEditingController();
  final productYoutube = TextEditingController();
  final productVersion = TextEditingController();
  final productFileSize = TextEditingController();

  /// Duration options for the "New product" form — one `Label: cost` per
  /// line (key products only; empty = classic flat-price product).
  final productDurations = TextEditingController();

  /// MediaFire link for the "New product" form (saved once the product id
  /// exists — `app_files` documents reference their product).
  final productLink = TextEditingController();

  /// Shelf for the "New product" form: `key` | `apk` | `file`.
  String productType = 'key';

  // Reused by the Edit product dialog. Created once and disposed with this
  // State — disposing right after `await showDialog` raced the dialog's exit
  // animation (TextField cursor timer read a disposed controller → first
  // exception → "_dependents.isEmpty" assertion during teardown).
  final editName = TextEditingController();
  final editCost = TextEditingController();
  final editDesc = TextEditingController();
  final editYt = TextEditingController();
  final editVersion = TextEditingController();
  final editFileSize = TextEditingController();
  final editLink = TextEditingController();
  final editDurations = TextEditingController();

  /// Local image paths picked for the "New product" form (uploaded on create).
  List<String> pickedPaths = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _reloadModerators() async {
    try {
      final rows = await Backend.moderators();
      if (mounted) setState(() => moderators = rows);
    } catch (_) {}
  }

  Future<void> _manageModerators() async {
    if (!mounted) return;
    final input = TextEditingController();
    List<Map<String, dynamic>> searchResults = [];
    bool searching = false;
    bool loadingMods = true;
    Timer? searchDebounce;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) {
          if (loadingMods) {
            loadingMods = false;
            _reloadModerators().then((_) {
              if (ctx.mounted) setD(() {});
            });
          }
          return AlertDialog(
              backgroundColor: AppColors.surface,
              surfaceTintColor: Colors.transparent,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: const BorderSide(color: AppColors.border)),
            title: const Text('Moderators'),
            content: SizedBox(
              width: 400,
              height: 440,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextField(
                      controller: input,
                      decoration: const InputDecoration(
                        hintText: 'Search user by name or email',
                        prefixIcon: Icon(Icons.search),
                      ),
                      onChanged: (v) {
                        searchDebounce?.cancel();
                        final q = v.trim();
                        if (q.length < 2) {
                          setD(() => searchResults = []);
                          return;
                        }
                        setD(() => searching = true);
                        searchDebounce = Timer(
                          const Duration(milliseconds: 400),
                          () async {
                            try {
                              final rows = await Backend.searchAdminUsers(q);
                              if (ctx.mounted) {
                                setD(() {
                                  searchResults = rows;
                                  searching = false;
                                });
                              }
                            } catch (_) {
                              if (ctx.mounted) setD(() => searching = false);
                            }
                          },
                        );
                      },
                    ),
                    if (searching)
                      const Padding(
                        padding: EdgeInsets.all(8),
                        child: Center(child: CircularProgressIndicator()),
                      ),
                    for (final u in searchResults)
                      ListTile(
                        title: Text(
                          (u['displayName'] as String?)?.isNotEmpty == true
                              ? u['displayName'] as String
                              : (u['email'] as String? ?? ''),
                        ),
                        subtitle: Text(u['email'] as String? ?? ''),
                        trailing: (u['isModerator'] as bool? ?? false)
                            ? const Icon(Icons.check, color: AppColors.green)
                            : TextButton(
                                onPressed: () async {
                                  try {
                                    await Backend.promoteModerator(
                                      u['id'] as String,
                                    );
                                    await _reloadModerators();
                                    setD(() {});
                                  } catch (e) {
                                    if (ctx.mounted) {
                                      ScaffoldMessenger.of(ctx).showSnackBar(
                                        SnackBar(content: Text('Failed: $e')),
                                      );
                                    }
                                  }
                                },
                                child: const Text('Promote'),
                              ),
                      ),
                    const Divider(),
                    Text(
                      'Current moderators (${moderators.length})',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    if (moderators.isEmpty)
                      const Text(
                        'No moderators yet.',
                        style: TextStyle(color: AppColors.textDim),
                      )
                    else
                      for (final m in moderators)
                        ListTile(
                          title: Text(
                            (m['displayName'] as String?)?.isNotEmpty == true
                                ? m['displayName'] as String
                                : (m['email'] as String? ?? ''),
                          ),
                          subtitle: Text(m['id'] as String? ?? ''),
                          trailing: IconButton(
                            tooltip: 'Demote moderator',
                            icon: const Icon(Icons.remove_circle_outline),
                            onPressed: () async {
                              try {
                                await Backend.demoteModerator(
                                  m['id'] as String,
                                );
                                await _reloadModerators();
                                setD(() {});
                              } catch (e) {
                                if (ctx.mounted) {
                                  ScaffoldMessenger.of(ctx).showSnackBar(
                                    SnackBar(content: Text('Failed: $e')),
                                  );
                                }
                              }
                            },
                          ),
                        ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () {
                  searchDebounce?.cancel();
                  Navigator.pop(ctx);
                },
                child: const Text('Close'),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _manageSubscriptions() async {
    if (!mounted) return;
    List<Map<String, dynamic>> requests = [];
    bool loading = true;
    String filter = 'pending';
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) {
          if (loading) {
            loading = false;
            Backend.adminSubscriptionRequests(status: filter).then((rows) {
              if (ctx.mounted) setD(() => requests = rows);
            }).catchError((_) {});
          }
          return AlertDialog(
              backgroundColor: AppColors.surface,
              surfaceTintColor: Colors.transparent,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: const BorderSide(color: AppColors.border)),
            title: const Text('Subscription requests'),
            content: SizedBox(
              width: 520,
              height: 560,
              child: Column(
                children: [
                  Wrap(
                    spacing: 4,
                    children: [
                      for (final f in ['pending', 'approved', 'rejected', 'all'])
                        ChoiceChip(
                          label: Text(f),
                          selected: filter == f,
                          onSelected: (_) {
                            setD(() {
                              filter = f;
                              loading = true;
                              requests = [];
                            });
                          },
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: ListView(
                      children: [
                        if (requests.isEmpty)
                          const Padding(
                            padding: EdgeInsets.all(16),
                            child: Text('No requests.'),
                          ),
                        for (final r in requests)
                          Card(
                            child: Padding(
                              padding: const EdgeInsets.all(8),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${r['displayName']} (${r['email']})',
                                    style: const TextStyle(fontWeight: FontWeight.w700),
                                  ),
                                  Text('Plan: ${r['planCode']} • ${r['status']}'),
                                  Text('Submitted: ${r['createdAt']}'),
                                  if (r['receiptUrl'] != null)
                                    Padding(
                                      padding: const EdgeInsets.only(top: 8),
                                      child: Image.network(
                                        r['receiptUrl'] as String,
                                        height: 120,
                                        fit: BoxFit.contain,
                                        errorBuilder: (_, _, _) =>
                                            const Text('Receipt unavailable'),
                                      ),
                                    ),
                                  if (r['status'] == 'pending') ...[
                                    const SizedBox(height: 8),
                                    Row(
                                      children: [
                                        FilledButton(
                                          onPressed: () async {
                                            try {
                                              await Backend.approveSubscriptionRequest(
                                                '${r['id']}',
                                              );
                                              final rows = await Backend.adminSubscriptionRequests(
                                                status: filter,
                                              );
                                              if (ctx.mounted) {
                                                setD(() => requests = rows);
                                                ScaffoldMessenger.of(ctx).showSnackBar(
                                                  const SnackBar(content: Text('Approved')),
                                                );
                                              }
                                            } catch (e) {
                                              if (ctx.mounted) {
                                                ScaffoldMessenger.of(ctx).showSnackBar(
                                                  SnackBar(content: Text('Failed: $e')),
                                                );
                                              }
                                            }
                                          },
                                          child: const Text('Approve'),
                                        ),
                                        const SizedBox(width: 8),
                                        OutlinedButton(
                                          onPressed: () async {
                                            try {
                                              await Backend.rejectSubscriptionRequest(
                                                '${r['id']}',
                                              );
                                              final rows = await Backend.adminSubscriptionRequests(
                                                status: filter,
                                              );
                                              if (ctx.mounted) {
                                                setD(() => requests = rows);
                                              }
                                            } catch (e) {
                                              if (ctx.mounted) {
                                                ScaffoldMessenger.of(ctx).showSnackBar(
                                                  SnackBar(content: Text('Failed: $e')),
                                                );
                                              }
                                            }
                                          },
                                          child: const Text('Reject'),
                                        ),
                                      ],
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Close'),
              ),
            ],
          );
        },
      ),
    );
  }

  @override
  void dispose() {
    productName.dispose();
    productCost.dispose();
    productDesc.dispose();
    productYoutube.dispose();
    productVersion.dispose();
    productFileSize.dispose();
    productLink.dispose();
    productDurations.dispose();
    announcementTitle.dispose();
    announcementBody.dispose();
    bannedWordInput.dispose();
    muteHoursInput.dispose();
    editName.dispose();
    editCost.dispose();
    editDesc.dispose();
    editYt.dispose();
    editVersion.dispose();
    editFileSize.dispose();
    editLink.dispose();
    editDurations.dispose();
    super.dispose();
  }

  /// Segmented "Keys / APK / File" picker shared by the create + edit forms.
  Widget _typePicker(String value, ValueChanged<String> onChanged) {
    Widget chip(String id, String label, IconData icon) {
      final on = value == id;
      return Expanded(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => onChanged(id),
          child: AnimatedContainer(
            duration: kMotionBase,
            curve: kPremiumCurve,
            height: 40,
            decoration: BoxDecoration(
              gradient: on ? kNeonGradient : null,
              color: on ? null : AppColors.surfaceHigh,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: on
                    ? Colors.white.withValues(alpha: 0.25)
                    : AppColors.border,
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  icon,
                  size: 15,
                  color: on ? Colors.white : AppColors.textDim,
                ),
                const SizedBox(width: 6),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: on ? Colors.white : AppColors.textDim,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionLabel('WHAT IS THIS PRODUCT?'),
        Row(
          children: [
            chip('key', 'Key', Icons.key_rounded),
            const SizedBox(width: 8),
            chip('apk', 'APK', Icons.android_rounded),
            const SizedBox(width: 8),
            chip('file', 'File', Icons.insert_drive_file_outlined),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          value == 'key'
              ? 'Buyers claim a license key from your stock.'
              : 'Buyers unlock a MediaFire download with their coins.',
          style: const TextStyle(color: AppColors.textDim, fontSize: 12),
        ),
      ],
    );
  }

  Future<void> _load() async {
    setState(() {
      loading = true;
      message = '';
    });
    try {
      final results = await Future.wait<Object>([
        Backend.allProducts(),
        // Best-effort: the panel still works if `keys` can't be read.
        Backend.listKeys().catchError((_) => <StockEntry>[]),
        Backend.mutedUsers().catchError((_) => <MutedUser>[]),
        Backend.bannedWords().catchError((_) => <BannedWord>[]),
        Backend.moderation().catchError((_) => const Moderation()),
        Backend.announcements().catchError((_) => <Announcement>[]),
      ]);
      if (!mounted) return;
      final mod = results[4] as Moderation;
      setState(() {
        products = results[0] as List<Product>;
        keys = results[1] as List<StockEntry>;
        mutedUsers = results[2] as List<MutedUser>;
        bannedWords = results[3] as List<BannedWord>;
        announcements = results[5] as List<Announcement>;
        blockLinks = mod.blockLinks;
        muteHoursInput.text = '${mod.muteHours}';
        loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        message = 'Load failed: $e';
        loading = false;
      });
    }
  }

  /// Unmutes a user in world chat, then reloads the panel (the muted list
  /// is the source of truth — see [mutedUsers]).
  Future<void> _unmuteUser(MutedUser user) async {
    setState(() => busy = true);
    try {
      await Backend.setChatMuted(user.id, false);
      if (!mounted) return;
      await _load();
      // _load() clears `message` - set the banner after it so it survives.
      if (!mounted) return;
      setState(
        () => message =
            'Unmuted ${user.name.isNotEmpty ? user.name : user.email}.',
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => message = 'Unmute failed: $e');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  /// Adds a banned word; the PHP cron applies it to recent messages.
  Future<void> _addBannedWord() async {
    final word = bannedWordInput.text.trim();
    if (word.isEmpty) return;
    setState(() => busy = true);
    try {
      await Backend.addBannedWord(word);
      bannedWordInput.clear();
      if (!mounted) return;
      await _load();
      if (!mounted) return;
      setState(() => message = 'Banned word added.');
    } catch (e) {
      if (!mounted) return;
      setState(() => message = 'Add failed: $e');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  /// Removes a banned word.
  Future<void> _deleteBannedWord(int id) async {
    setState(() => busy = true);
    try {
      await Backend.deleteBannedWord(id);
      if (!mounted) return;
      await _load();
      if (!mounted) return;
      setState(() => message = 'Banned word removed.');
    } catch (e) {
      if (!mounted) return;
      setState(() => message = 'Delete failed: $e');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  /// Saves block-links + mute duration.
  Future<void> _saveModeration() async {
    final hours = int.tryParse(muteHoursInput.text.trim()) ?? 24;
    setState(() => busy = true);
    try {
      await Backend.saveModeration(blockLinks: blockLinks, muteHours: hours);
      if (!mounted) return;
      await _load();
      if (!mounted) return;
      setState(() => message = 'Moderation settings saved.');
    } catch (e) {
      if (!mounted) return;
      setState(() => message = 'Save failed: $e');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  /// Saves an announcement, then lets the API try to push it.
  Future<void> _sendAnnouncement() async {
    final title = announcementTitle.text.trim();
    final text = announcementBody.text.trim();
    if (title.isEmpty || text.isEmpty) {
      setState(
        () => message = 'Announcement failed: title and body are required.',
      );
      return;
    }
    setState(() => busy = true);
    try {
      final pushed = await Backend.sendAnnouncement(title: title, body: text);
      if (!mounted) return;
      setState(() {
        message = pushed
            ? 'Announcement posted and pushed.'
            : 'Announcement posted. Push is not configured on this server.';
        announcementTitle.clear();
        announcementBody.clear();
      });
      widget.onAnnouncementSent?.call();
      await _reloadAnnouncements();
    } catch (e) {
      if (!mounted) return;
      setState(() => message = 'Announcement failed: $e');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  /// Live announcements only, best-effort — the panel works without it.
  Future<void> _reloadAnnouncements() async {
    try {
      final rows = await Backend.announcements();
      if (mounted) setState(() => announcements = rows);
    } catch (_) {}
  }

  /// Takes an announcement down from the banner and the history. The row is
  /// kept server-side; a push that already reached a phone stays there.
  Future<void> _deleteAnnouncement(Announcement a) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
              backgroundColor: AppColors.surface,
              surfaceTintColor: Colors.transparent,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: const BorderSide(color: AppColors.border)),
        title: Text('Delete "${a.title}"?'),
        content: const Text(
          'It disappears from the banner and the announcement history for '
          'everyone. A push that already reached a phone stays there.',
          style: TextStyle(
            color: AppColors.textDim,
            fontSize: 13.5,
            height: 1.45,
          ),
        ),
        actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.red),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true) return;

    setState(() {
      busy = true;
      message = '';
    });
    try {
      await Backend.deleteAnnouncement(a.id);
      await _reloadAnnouncements();
      if (!mounted) return;
      setState(() => message = 'Deleted "${a.title}".');
      // Same shell refresh as a post: the banner may be showing this one.
      widget.onAnnouncementSent?.call();
    } catch (e) {
      if (mounted) setState(() => message = 'Delete failed: $e');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  /// Uploads the picked images to the site's FTP storage and returns their
  /// relative paths (uploads/products/...), which the API turns into URLs.
  Future<List<String>?> _pickImages() async {
    final picked = await FilePicker.platform.pickFiles(
      type: FileType.image,
      allowMultiple: true,
    );
    if (picked == null || picked.files.isEmpty) return null;

    final urls = <String>[];
    for (final f in picked.files) {
      final path = f.path;
      if (path == null) continue;
      if (mounted) setState(() => message = 'Uploading ${f.name}…');
      try {
        urls.add(await Backend.uploadProductImage(path));
      } catch (e) {
        if (mounted) setState(() => message = 'Upload failed: $e');
        break;
      }
    }
    if (mounted) setState(() => message = '');
    return urls.isEmpty ? null : urls;
  }

  Future<void> _addProduct() async {
    final name = productName.text.trim();
    final cost = int.tryParse(productCost.text.trim());
    if (name.isEmpty || cost == null || cost < 0) {
      setState(() => message = 'Enter a product name and a valid cost.');
      return;
    }
    // Duration options (key products only) — validated before any upload so
    // a typo doesn't leave orphaned images behind.
    var durationsJson = '';
    if (productType == 'key') {
      final parsed = _parseDurationInput(productDurations.text);
      if (parsed.error.isNotEmpty) {
        setState(() => message = parsed.error);
        return;
      }
      durationsJson = _encodeDurations(parsed.options);
    }
    setState(() {
      busy = true;
      message = '';
    });
    try {
      final newId = await Backend.createProduct(
        name: name,
        cost: cost,
        description: productDesc.text.trim(),
        youtubeUrl: productYoutube.text.trim(),
        imageIds: pickedPaths,
        type: productType,
        version: productVersion.text.trim(),
        fileSize: productFileSize.text.trim(),
        durations: durationsJson,
      );
      // Attach the MediaFire link for app-store products. The link lives in
      // `app_files` (team:admins only) so buyers can't read it before paying.
      final link = productLink.text.trim();
      if (productType != 'key' && link.isNotEmpty) {
        await Backend.upsertAppFile(newId, link);
      }
      productName.clear();
      productCost.clear();
      productDesc.clear();
      productYoutube.clear();
      productVersion.clear();
      productFileSize.clear();
      productLink.clear();
      productDurations.clear();
      setState(() {
        pickedPaths = [];
        productType = 'key';
        showNewForm = false;
      });
      await _load();
      // _load() clears `message` — set the banner after it so it survives.
      if (mounted) setState(() => message = 'Product "$name" created.');
    } catch (e) {
      if (mounted) setState(() => message = 'Create failed: $e');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  /// Edit name / cost / description / YouTube / images of an existing product.
  Future<void> _editProduct(Product p) async {
    // Seed the reusable controllers (they live on this State, not the dialog).
    editName.text = p.name;
    editCost.text = '${p.cost}';
    editDesc.text = p.description;
    editYt.text = p.youtubeUrl;
    editVersion.text = p.version;
    editFileSize.text = p.fileSize;
    editDurations.text = [
      for (final d in p.durations) '${d.label}: ${d.cost}',
    ].join('\n');
    var type = p.type;
    // MediaFire links are admin-only. Fetch in the background so the dialog
    // opens instantly; saving is gated on [linkLoaded] so a slow/failed fetch
    // can never wipe a paid download.
    var linkLoaded = false;
    var dialogOpen = false;
    editLink.text = '';
    if (!mounted) return;
    void Function(void Function()) setDialogState = (_) {};
    Backend.appFileFor(p.id)
        .then((v) {
          if (!mounted) return;
          editLink.text = v;
          linkLoaded = true;
          if (dialogOpen) setDialogState(() {});
        })
        .catchError((_) {
          if (!mounted) return;
          linkLoaded = false;
          if (dialogOpen) setDialogState(() {});
        });
    var remoteIds = <String>[...p.imageIds];
    var localPaths = <String>[];

    dialogOpen = true;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        var busy = false;
        var err = '';
        return StatefulBuilder(
          builder: (ctx, setD) {
            setDialogState = setD;
            Future<void> save() async {
              final n = editName.text.trim();
              final c = int.tryParse(editCost.text.trim());
              if (n.isEmpty || c == null || c < 0) {
                setD(() => err = 'Enter a name and a valid cost.');
                return;
              }
              var durationsJson = '';
              if (type == 'key') {
                final parsed = _parseDurationInput(editDurations.text);
                if (parsed.error.isNotEmpty) {
                  setD(() => err = parsed.error);
                  return;
                }
                durationsJson = _encodeDurations(parsed.options);
              }
              setD(() {
                busy = true;
                err = '';
              });
              try {
                await Backend.updateProduct(
                  productId: p.id,
                  name: n,
                  cost: c,
                  description: editDesc.text.trim(),
                  youtubeUrl: editYt.text.trim(),
                  imageIds: [...remoteIds, ...localPaths],
                  type: type,
                  version: editVersion.text.trim(),
                  fileSize: editFileSize.text.trim(),
                  durations: durationsJson,
                );
                // Keep the MediaFire link in sync for app-store products.
                final link = editLink.text.trim();
                if (type != 'key' && linkLoaded) {
                  if (link.isNotEmpty) {
                    await Backend.upsertAppFile(p.id, link);
                  } else {
                    await Backend.deleteAppFile(p.id);
                  }
                }
                // Links are gone from the list — nothing to delete in storage.
                if (ctx.mounted) Navigator.pop(ctx, true);
              } catch (e) {
                if (ctx.mounted) {
                  setD(() {
                    busy = false;
                    err = 'Save failed: $e';
                  });
                }
              }
            }

            Widget thumb(Widget image, VoidCallback onRemove) => Stack(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: SizedBox(width: 66, height: 66, child: image),
                ),
                Positioned(
                  right: 3,
                  top: 3,
                  child: Semantics(
                    button: true,
                    label: 'Remove',
                    child: GestureDetector(
                      onTap: onRemove,
                      child: Container(
                        padding: const EdgeInsets.all(2),
                        decoration: const BoxDecoration(
                          color: Colors.black87,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.close,
                          size: 14,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            );

            // Back button / barrier can't dismiss while a save is in flight.
            return PopScope(
              canPop: !busy,
              child: AlertDialog(
              backgroundColor: AppColors.surface,
              surfaceTintColor: Colors.transparent,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: const BorderSide(color: AppColors.border)),
                title: const Text('Edit product'),
                content: SingleChildScrollView(
                  child: SizedBox(
                    width: double.maxFinite,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        TextField(
                          controller: editName,
                          decoration: const InputDecoration(
                            hintText: 'Product name',
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: editCost,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            hintText: 'Cost in coins',
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: editDesc,
                          maxLines: 3,
                          decoration: const InputDecoration(
                            hintText: 'Description (optional)',
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: editYt,
                          decoration: const InputDecoration(
                            hintText: 'YouTube link (optional)',
                            prefixIcon: Icon(Icons.ondemand_video_outlined),
                          ),
                        ),
                        const SizedBox(height: 14),
                        _typePicker(type, (v) => setD(() => type = v)),
                        if (type == 'key') ...[
                          const SizedBox(height: 12),
                          TextField(
                            controller: editDurations,
                            maxLines: 3,
                            decoration: const InputDecoration(
                              hintText:
                                  'Duration options, one per line — '
                                  'e.g. 1 Hour: 10 / 1 Day: 25 (optional)',
                              prefixIcon: Icon(Icons.timelapse_rounded),
                            ),
                          ),
                          const SizedBox(height: 6),
                          const Text(
                            'Each line is "Label: coins". Buyers pick a '
                            'duration on the product page; keys pasted in '
                            'the Keys dialog belong to the selected pool. '
                            'Leave empty for a single flat price.',
                            style: TextStyle(
                              color: AppColors.textDim,
                              fontSize: 11.5,
                            ),
                          ),
                        ],
                        if (type != 'key') ...[
                          const SizedBox(height: 12),
                          TextField(
                            controller: editVersion,
                            decoration: const InputDecoration(
                              hintText: 'Version, e.g. 1.2.0 (optional)',
                              prefixIcon: Icon(Icons.tag_rounded),
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: editFileSize,
                            decoration: const InputDecoration(
                              hintText: 'Size label, e.g. 24 MB (optional)',
                              prefixIcon: Icon(Icons.data_usage_rounded),
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: editLink,
                            decoration: const InputDecoration(
                              hintText: 'MediaFire link buyers will unlock',
                              prefixIcon: Icon(Icons.cloud_download_outlined),
                            ),
                          ),
                          const SizedBox(height: 6),
                          const Text(
                            'Paste the mediafire.com/file/… page link (or a direct '
                            'download link). Buyers only get it after paying.',
                            style: TextStyle(
                              color: AppColors.textDim,
                              fontSize: 11.5,
                            ),
                          ),
                        ],
                        const SizedBox(height: 16),
                        const SectionLabel('Images'),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final id in [...remoteIds])
                              thumb(
                                CachedNetworkImage(
                                  imageUrl: Backend.imageUrl(id, width: 200),
                                  fit: BoxFit.cover,
                                  width: 66,
                                  height: 66,
                                  // 66px thumb at 2x.
                                  memCacheWidth: 132,
                                  memCacheHeight: 132,
                                  errorWidget: (c, url, e) => Container(
                                    color: AppColors.surfaceHigh,
                                    child: const Icon(
                                      Icons.broken_image_outlined,
                                      color: AppColors.textDim,
                                      size: 20,
                                    ),
                                  ),
                                ),
                                () => setD(() {
                                  remoteIds = remoteIds
                                      .where((x) => x != id)
                                      .toList();
                                }),
                              ),
                            for (final path in [...localPaths])
                              thumb(
                                CachedNetworkImage(
                                  imageUrl: path,
                                  fit: BoxFit.cover,
                                  width: 66,
                                  height: 66,
                                  // 66px thumb at 2x.
                                  memCacheWidth: 132,
                                  memCacheHeight: 132,
                                  errorWidget: (c, url, e) => Container(
                                    color: AppColors.surfaceHigh,
                                    child: const Icon(
                                      Icons.broken_image_outlined,
                                      color: AppColors.textDim,
                                      size: 20,
                                    ),
                                  ),
                                ),
                                () => setD(
                                  () => localPaths = localPaths
                                      .where((x) => x != path)
                                      .toList(),
                                ),
                              ),
                            InkWell(
                              borderRadius: BorderRadius.circular(12),
                              onTap: busy
                                  ? null
                                  : () async {
                                      final picked = await _pickImages();
                                      if (picked != null && picked.isNotEmpty) {
                                        setD(
                                          () => localPaths = [
                                            ...localPaths,
                                            ...picked,
                                          ],
                                        );
                                      }
                                    },
                              child: Container(
                                width: 66,
                                height: 66,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: AppColors.border),
                                  color: AppColors.surfaceHigh,
                                ),
                                child: const Icon(
                                  Icons.add_photo_alternate_outlined,
                                  color: AppColors.cyan,
                                  size: 24,
                                ),
                              ),
                            ),
                          ],
                        ),
                        if (err.isNotEmpty) ...[
                          const SizedBox(height: 12),
                          Text(
                            err,
                            style: const TextStyle(
                              color: AppColors.red,
                              fontSize: 13,
                            ),
                          ),
                        ],
                        if (busy) ...[
                          const SizedBox(height: 14),
                          const Center(
                            child: CircularProgressIndicator(strokeWidth: 2.6),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                actions: [
                  TextButton(
                    onPressed: busy ? null : () => Navigator.pop(ctx, false),
                    child: const Text('Cancel'),
                  ),
                  NeonButton(
                    dense: true,
                    onPressed: busy ? null : save,
                    child: const Text('Save'),
                  ),
                ],
              ),
            );
          },
        );
      },
    );

    // NOTE: edit* controllers are NOT disposed here — the dialog route is
    // still animating out and its TextFields are still mounted. They are
    // disposed with this State (see dispose()).
    dialogOpen = false;
    if (ok == true && mounted) {
      // _load() clears `message` — set the banner after it so it survives.
      await _load();
      if (mounted) setState(() => message = 'Product "${p.name}" updated.');
    }
  }

  Future<void> _toggleActive(Product p) async {
    try {
      await Backend.setProductActive(p.id, !p.active);
      await _load();
    } catch (e) {
      setState(() => message = 'Update failed: $e');
    }
  }

  /// Short uid for the claimed-by line: `69a74b6d…`
  String _shortId(String id) {
    if (id.isEmpty) return '—';
    if (id.length <= 8) return id;
    return '${id.substring(0, 8)}…';
  }

  /// Keeps a raw error readable inside a dialog row (single line, clipped).
  static String _trimErr(Object e) {
    final t = '$e'.trim().replaceAll(RegExp(r'\s+'), ' ');
    return t.length <= 90 ? t : '${t.substring(0, 87)}…';
  }

  String _claimDate(String iso) {
    if (iso.isEmpty) return '—';
    return iso.length >= 10 ? iso.substring(0, 10) : iso;
  }

  /// Live label for the paste-and-add button: 'Adding…' / 'Add keys' /
  /// 'Add 12 keys' as the admin types.
  String _addLabel(String text, bool adding) {
    if (adding) return 'Adding…';
    final n = text
        .split('\n')
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .length;
    return n == 0 ? 'Add keys' : 'Add $n key${n == 1 ? '' : 's'}';
  }

  /// Parses the duration textarea — one `Label: cost` per line.
  /// Returns the parsed options plus an error message (empty = valid);
  /// blank input is valid (flat-price product).
  ({List<ProductDuration> options, String error}) _parseDurationInput(
    String raw,
  ) {
    final options = <ProductDuration>[];
    final seen = <String>{};
    for (final line in raw.split('\n')) {
      final t = line.trim();
      if (t.isEmpty) continue;
      final sep = t.lastIndexOf(':');
      if (sep <= 0) {
        return (
          options: const <ProductDuration>[],
          error: 'Use "Label: cost" per line — problem with "$t".',
        );
      }
      final label = t.substring(0, sep).trim();
      final cost = int.tryParse(t.substring(sep + 1).trim());
      if (label.isEmpty || cost == null || cost < 0) {
        return (
          options: const <ProductDuration>[],
          error: 'Use "Label: cost" per line — problem with "$t".',
        );
      }
      if (label.length > 64) {
        return (
          options: const <ProductDuration>[],
          error: 'Duration labels must be 64 characters or fewer.',
        );
      }
      if (!seen.add(label)) {
        return (
          options: const <ProductDuration>[],
          error: 'Duplicate duration label "$label".',
        );
      }
      options.add(ProductDuration(label: label, cost: cost));
    }
    return (options: options, error: '');
  }

  /// Encodes parsed options for the `durations` column (JSON array).
  /// Empty list → `''` so clearing the field clears the column.
  String _encodeDurations(List<ProductDuration> options) => options.isEmpty
      ? ''
      : jsonEncode([
          for (final d in options) {'label': d.label, 'cost': d.cost},
        ]);

  /// Confirms then removes one available key from the stock.
  /// Returns true when the row was actually deleted.
  Future<bool> _deleteKey(StockEntry k) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
              backgroundColor: AppColors.surface,
              surfaceTintColor: Colors.transparent,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: const BorderSide(color: AppColors.border)),
        title: const Text('Delete key?'),
        content: Row(
          children: [
            const CircleAvatar(
              radius: 18,
              backgroundColor: Color(0x26E5484D),
              child: Icon(Icons.delete_forever, color: AppColors.red, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                k.keyText,
                style: const TextStyle(fontFamily: 'monospace', fontSize: 13),
              ),
            ),
          ],
        ),
        actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.red),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true) return false;
    try {
      await Backend.deleteKey(k.keyId);
      if (mounted) {
        setState(() => keys = keys.where((x) => x.keyId != k.keyId).toList());
      }
      return true;
    } catch (e) {
      if (mounted) setState(() => message = 'Delete failed: $e');
      return false;
    }
  }

  /// Shared confirm for the bulk-delete buttons. Destructive and
  /// irreversible, so every path through them states exactly how many rows
  /// are about to die.
  Future<bool> _confirmBulk(String title, String body) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
              backgroundColor: AppColors.surface,
              surfaceTintColor: Colors.transparent,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: const BorderSide(color: AppColors.border)),
        title: Text(title),
        content: Text(
          body,
          style: const TextStyle(
            color: AppColors.textDim,
            fontSize: 13.5,
            height: 1.45,
          ),
        ),
        actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.red),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    return ok == true;
  }

  /// Red destructive action used by the Keys dialog's bulk-delete row.
  Widget _dangerButton({
    required String label,
    required bool enabled,
    required VoidCallback onPressed,
  }) {
    return FilledButton(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.red.withValues(alpha: 0.12),
        foregroundColor: AppColors.red,
        disabledBackgroundColor: AppColors.surfaceHigh,
        disabledForegroundColor: AppColors.textDim,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
        visualDensity: VisualDensity.compact,
      ),
      onPressed: enabled ? onPressed : null,
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800),
      ),
    );
  }

  /// Per-product stock: what's still available + what buyers already claimed.
  /// Both lists mutate inside the dialog so it stays in sync after a delete.
  Future<void> _showKeys(Product p) async {
    var avail = keys.where((k) => k.productId == p.id && !k.claimed).toList();
    var claimed = keys.where((k) => k.productId == p.id && k.claimed).toList();
    var adding = false;
    var addErr = '';
    var addInfo = '';
    var addStep = ''; // live 'Adding 120/500…' while a paste is posting
    var bulkBusy = false;
    var bulkStep = ''; // live 'Deleting 120/480…' during a bulk delete
    var bulkErr = '';

    // Server-side totals — accurate counts from the database (`null` = not loaded yet).
    int? totalKeys;
    int? usedTotal;
    var durationCounts = <String, int>{};
    var filterPool = true;
    final keyInput = TextEditingController();

    // Pool that newly pasted keys join (duration products only).
    var keyDuration = p.hasDurations ? p.durations.first.label : '';

    // The dialog may be dismissed while the stock refresh is in flight —
    // only poke its StatefulBuilder while it is still on screen.
    var open = true;
    StateSetter? refresh;

    /// Re-reads server-side totals for all pools and overall counts.
    Future<void> reloadCounts() async {
      try {
        // Parallel — serial awaits cost 2+N round-trips per stock refresh.
        final results = await Future.wait<int>([
          Backend.countKeys(p.id),
          Backend.countKeys(p.id, usedOnly: true),
          ...p.durations.map(
            (d) => Backend.countAvailableKeys(p.id, duration: d.label),
          ),
        ]);
        final all = results[0];
        final used = results[1];
        final dCounts = <String, int>{};
        for (var i = 0; i < p.durations.length; i++) {
          final d = p.durations[i];
          final c = results[i + 2];
          if (c >= 0) {
            dCounts[d.label] = c;
          } else {
            dCounts[d.label] = avail.where((k) => k.duration == d.label).length;
          }
        }
        if (open) {
          refresh?.call(() {
            totalKeys = all;
            usedTotal = used;
            durationCounts = dCounts;
          });
        }
      } catch (_) {
        // Counts are decoration — the dialog still works without them.
      }
    }

    /// Loads full stock (up to 5 000 keys) and re-syncs all counts.
    Future<void> loadFreshStock() async {
      try {
        final fresh = await Backend.keysForProduct(p.id, limit: 5000);
        if (mounted) {
          setState(
            () => keys = [...keys.where((x) => x.productId != p.id), ...fresh],
          );
        }
        if (open) {
          refresh?.call(() {
            avail = fresh.where((k) => !k.claimed).toList();
            claimed = fresh.where((k) => k.claimed).toList();
          });
        }
      } catch (_) {
        // Keep the state-derived lists — viewing and copying still work.
      }
      await reloadCounts();
    }

    /// Bulk sweep, pages of 100 server-side: [usedOnly] erases only the
    /// claimed rows, otherwise every key of this product.
    Future<void> bulkDelete({required bool usedOnly}) async {
      if (bulkBusy) return;
      final count = usedOnly
          ? (usedTotal ?? claimed.length)
          : (totalKeys ?? (avail.length + claimed.length));
      if (count == 0) return;
      final plural = count == 1 ? '' : 's';
      final ok = await _confirmBulk(
        usedOnly ? 'Delete $count used key$plural?' : 'Delete all $count keys?',
        usedOnly
            ? 'Every claimed key of "${p.name}" is erased from the database — '
                  'the stock list stays tidy while buyers keep the keys they '
                  'already received. This cannot be undone.'
            : 'Every key of "${p.name}" — used and unused — is erased from '
                  'the database. This cannot be undone.',
      );
      if (!ok || !open) return;

      refresh?.call(() {
        bulkBusy = true;
        bulkErr = '';
        bulkStep = 'Deleting 0/$count…';
      });
      try {
        final failed = await Backend.deleteKeysForProduct(
          p.id,
          usedOnly: usedOnly,
          onProgress: (done, total) {
            if (!open) return;
            if (done != total && done % 25 != 0) return;
            refresh?.call(
              () => bulkStep = total > 0
                  ? 'Deleting $done/$total…'
                  : 'Deleting $done…',
            );
          },
        );

        await loadFreshStock();
        if (open && failed > 0) {
          refresh?.call(
            () =>
                bulkErr = '$failed row(s) could not be deleted — run it again.',
          );
        }
      } catch (e) {
        if (open) {
          refresh?.call(() => bulkErr = 'Delete failed: ${_trimErr(e)}');
        }
      } finally {
        if (open) {
          refresh?.call(() {
            bulkBusy = false;
            bulkStep = '';
          });
        }
      }
    }

    final dialog = Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) {
          refresh = setD;

          // Server-side totals (fall back to the list length until the
          // counts land — both arrive together in [reloadCounts]).
          final hasCounts = totalKeys != null && usedTotal != null;
          final claimedTotal = hasCounts ? usedTotal! : claimed.length;
          final availTotal = hasCounts ? totalKeys! - usedTotal! : avail.length;
          final allTotal = hasCounts
              ? totalKeys!
              : avail.length + claimed.length;

          final poolAvail = p.hasDurations && filterPool
              ? avail.where((k) => k.duration == keyDuration).toList()
              : avail;
          final poolTotal = p.hasDurations && filterPool
              ? (durationCounts[keyDuration] ?? poolAvail.length)
              : availTotal;

          Future<void> removeKey(StockEntry k) async {
            if (!await _deleteKey(k)) return;
            setD(() {
              avail = avail.where((x) => x.keyId != k.keyId).toList();
              claimed = claimed.where((x) => x.keyId != k.keyId).toList();
              if (durationCounts.containsKey(k.duration) &&
                  durationCounts[k.duration]! > 0) {
                durationCounts[k.duration] = durationCounts[k.duration]! - 1;
              }
              if (totalKeys != null && totalKeys! > 0) {
                totalKeys = totalKeys! - 1;
              }
            });
          }

          Future<void> copyKey(String text) async {
            await Clipboard.setData(ClipboardData(text: text));
            if (ctx.mounted) {
              ScaffoldMessenger.of(ctx).showSnackBar(
                const SnackBar(
                  content: Text('Key copied'),
                  duration: Duration(milliseconds: 1200),
                ),
              );
            }
          }

          Future<void> addPasted() async {
            final lines = keyInput.text
                .split('\n')
                .map((s) => s.trim())
                .where((s) => s.isNotEmpty)
                .toList();
            if (lines.isEmpty) {
              if (ctx.mounted) {
                setD(() => addErr = 'Paste at least one key (one per line).');
              }
              return;
            }
            if (ctx.mounted) {
              setD(() {
                adding = true;
                addErr = '';
                addInfo = '';
                addStep = '';
              });
            }
            try {
              final res = await Backend.addKeys(
                productId: p.id,
                keys: lines,
                duration: p.hasDurations ? keyDuration : '',
                onProgress: (done, total, status) {
                  if (!ctx.mounted) return;
                  if (status != null && status.isNotEmpty) {
                    setD(() => addStep = status);
                    return;
                  }
                  if (done != total && done % 5 != 0) return;
                  setD(() => addStep = 'Adding $done/$total…');
                },
              );
              await loadFreshStock();
              if (ctx.mounted) {
                setD(() {
                  addStep = '';
                  if (res.ok) {
                    keyInput.clear();
                    addErr = '';
                    if (res.skipped > 0 && res.added > 0) {
                      addInfo =
                          'Added ${res.added} keys (${res.skipped} already existed in stock — skipped).';
                    } else if (res.added == 0 && res.skipped > 0) {
                      addInfo =
                          'All ${res.skipped} keys already exist in stock — skipped.';
                    } else {
                      addInfo = 'Added all ${res.added} keys.';
                    }
                  } else {
                    keyInput.text = res.failedKeys.join('\n');
                    final skippedMsg = res.skipped > 0
                        ? ' (${res.skipped} existing skipped)'
                        : '';
                    addErr =
                        'Added ${res.added} of ${lines.length} keys$skippedMsg — '
                        '${res.failed} failed'
                        '${res.lastError.isEmpty ? '' : ' (${_trimErr(res.lastError)})'}. '
                        'Failed keys were kept in the text box for retry.';
                    addInfo = '';
                  }
                });
              }
            } catch (e) {
              if (ctx.mounted) {
                setD(() {
                  addErr = 'Add failed: ${_trimErr(e)}';
                  addStep = '';
                });
              }
            } finally {
              if (ctx.mounted) setD(() => adding = false);
            }
          }

          return Scaffold(
            backgroundColor: Colors.black,
            appBar: AppBar(
              backgroundColor: Colors.black,
              surfaceTintColor: Colors.transparent,
              elevation: 0,
              titleSpacing: 0,
              title: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: AppColors.text, fontSize: 16, fontWeight: FontWeight.w800)),
                  Text(' available ·  claimed', style: const TextStyle(color: AppColors.textDim, fontSize: 11.5, fontWeight: FontWeight.normal)),
                ],
              ),
              bottom: const PreferredSize(preferredSize: Size.fromHeight(1), child: Divider(height: 1, thickness: 1, color: AppColors.border)),
            ),
            body: ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
              children: [
                    SectionLabel('Add keys'),
                    if (p.hasDurations) ...[
                      // Pool picker — pasted keys are tagged with the
                      // selected duration; counts come from server tallies.
                      Wrap(
                        spacing: 7,
                        runSpacing: 7,
                        children: [
                          for (final d in p.durations)
                            InkWell(
                              borderRadius: BorderRadius.circular(10),
                              onTap: () => setD(() => keyDuration = d.label),
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 180),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 11,
                                  vertical: 7,
                                ),
                                decoration: BoxDecoration(
                                  color: keyDuration == d.label
                                      ? AppColors.cyan.withValues(alpha: 0.12)
                                      : AppColors.surfaceHigh,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: keyDuration == d.label
                                        ? AppColors.cyan
                                        : AppColors.border,
                                  ),
                                ),
                                child: Text(
                                  '${d.label} · '
                                  '${durationCounts[d.label] ?? avail.where((k) => k.duration == d.label).length}',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: keyDuration == d.label
                                        ? AppColors.text
                                        : AppColors.textDim,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Pasted keys join the selected pool.',
                        style: TextStyle(
                          color: AppColors.textDim,
                          fontSize: 11.5,
                        ),
                      ),
                      const SizedBox(height: 6),
                    ],
                    TextField(
                      controller: keyInput,
                      minLines: 3,
                      maxLines: 5,
                      onChanged: (_) => setD(() {}),
                      style: const TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 13,
                      ),
                      decoration: const InputDecoration(
                        hintText: 'Paste keys — one per line',
                      ),
                    ),
                    if (addInfo.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        addInfo,
                        style: const TextStyle(
                          color: AppColors.cyan,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                    if (addErr.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        addErr,
                        style: const TextStyle(
                          color: AppColors.red,
                          fontSize: 12,
                        ),
                      ),
                    ],
                    const SizedBox(height: 10),
                    NeonButton(
                      expand: true,
                      dense: true,
                      onPressed: adding || bulkBusy ? null : addPasted,
                      child: Text(
                        adding && addStep.isNotEmpty
                            ? addStep
                            : _addLabel(keyInput.text, adding),
                      ),
                    ),
                    const SizedBox(height: 14),
                    const Divider(height: 1, color: Color(0x14FFFFFF)),
                    SectionLabel('Bulk delete'),
                    Row(
                      children: [
                        Expanded(
                          child: _dangerButton(
                            label: 'Delete used ($claimedTotal)',
                            enabled: !adding && !bulkBusy && claimedTotal > 0,
                            onPressed: () => bulkDelete(usedOnly: true),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _dangerButton(
                            label: 'Delete all ($allTotal)',
                            enabled: !adding && !bulkBusy && allTotal > 0,
                            onPressed: () => bulkDelete(usedOnly: false),
                          ),
                        ),
                      ],
                    ),
                    if (bulkStep.isNotEmpty || bulkErr.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text(
                        bulkStep.isNotEmpty ? bulkStep : bulkErr,
                        style: TextStyle(
                          color: bulkStep.isNotEmpty
                              ? AppColors.textDim
                              : AppColors.red,
                          fontSize: 12,
                        ),
                      ),
                    ],
                    const SizedBox(height: 14),
                    const Divider(height: 1, color: Color(0x14FFFFFF)),
                    Row(
                      children: [
                        Expanded(
                          child: SectionLabel(
                            p.hasDurations && filterPool
                                ? '$keyDuration ($poolTotal)'
                                : 'Available ($availTotal)',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (p.hasDurations) ...[
                          const SizedBox(width: 8),
                          InkWell(
                            borderRadius: BorderRadius.circular(6),
                            onTap: () => setD(() => filterPool = !filterPool),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              child: Text(
                                filterPool ? 'Show all' : 'Only $keyDuration',
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: AppColors.cyan,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    if (poolAvail.isNotEmpty &&
                        poolAvail.length < poolTotal) ...[
                      const SizedBox(height: 2),
                      Text(
                        'Newest ${poolAvail.length} of $poolTotal listed.',
                        style: TextStyle(
                          color: AppColors.textDim,
                          fontSize: 11.5,
                        ),
                      ),
                    ],
                    if (poolAvail.isEmpty)
                      Text(
                        poolTotal > 0
                            ? '$poolTotal in the database — older than loaded view.'
                            : (p.hasDurations && filterPool
                                  ? 'No keys in $keyDuration pool.'
                                  : 'No keys in stock.'),
                        style: const TextStyle(
                          color: AppColors.textDim,
                          fontSize: 13,
                        ),
                      ),
                    for (final k in poolAvail.take(200))
                      Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Row(
                          children: [
                            Expanded(
                              child: InkWell(
                                borderRadius: BorderRadius.circular(8),
                                onTap: () => copyKey(k.keyText),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 6,
                                  ),
                                  child: Text(
                                    k.keyText,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontFamily: 'monospace',
                                      fontSize: 13,
                                      color: AppColors.cyan,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            if (p.hasDurations && k.duration.isNotEmpty) ...[
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.gold.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(
                                    color: AppColors.gold.withValues(
                                      alpha: 0.35,
                                    ),
                                  ),
                                ),
                                child: Text(
                                  k.duration,
                                  style: const TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.gold,
                                  ),
                                ),
                              ),
                            ],
                            IconButton(
                              tooltip: 'Delete key',
                              visualDensity: VisualDensity.compact,
                              color: AppColors.red,
                              icon: const Icon(Icons.delete_outline, size: 19),
                              onPressed: () => removeKey(k),
                            ),
                          ],
                        ),
                      ),
                    const SizedBox(height: 14),
                    SectionLabel('Claimed ($claimedTotal)'),
                    if (claimed.isNotEmpty &&
                        claimed.length < claimedTotal) ...[
                      const SizedBox(height: 2),
                      Text(
                        'Newest ${claimed.length} of $claimedTotal listed.',
                        style: TextStyle(
                          color: AppColors.textDim,
                          fontSize: 11.5,
                        ),
                      ),
                    ],
                    if (claimed.isEmpty)
                      Text(
                        claimedTotal > 0
                            ? '$claimedTotal in the database — '
                                  'older than this 200-row view.'
                            : 'Nothing claimed yet.',
                        style: const TextStyle(
                          color: AppColors.textDim,
                          fontSize: 13,
                        ),
                      ),
                    for (final k in claimed)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              k.keyText,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontFamily: 'monospace',
                                fontSize: 13,
                                color: AppColors.textDim,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${_claimDate(k.claimedAt)} · '
                              '${_shortId(k.claimedBy)}'
                              '${k.duration.isEmpty ? '' : ' · ${k.duration}'}',
                              style: const TextStyle(
                                fontSize: 11.5,
                                color: AppColors.textDim,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
            ),
          );
        },
      ),
      ),
    );
    await dialog;
    // The dialog is closing — dispose its controller after the exit frame.
    WidgetsBinding.instance.addPostFrameCallback((_) => keyInput.dispose());

    // Fold any dialog-side deletes back into the card counts.
    if (mounted) setState(() {});
  }

  /// Full product delete with a server-driven cascade (stock keys /
  /// MediaFire link / images). Leftovers are reported, never hidden;
  /// buyers keep the claims they already paid for.
  Future<void> _deleteProduct(Product p) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
              backgroundColor: AppColors.surface,
              surfaceTintColor: Colors.transparent,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: const BorderSide(color: AppColors.border)),
        title: Text('Delete "${p.name}"?'),
        content: const Text(
          'The product is removed from the store. Its stock keys, MediaFire '
          'link and images are cleaned up too. Buyers keep the downloads '
          'they already paid for.',
          style: TextStyle(
            color: AppColors.textDim,
            fontSize: 13.5,
            height: 1.45,
          ),
        ),
        actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.red),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true) return;

    setState(() {
      busy = true;
      message = '';
    });
    try {
      // The route cascades keys, images and the download link itself.
      await Backend.deleteProduct(p.id);

      // Reload from the database — the list must reflect what's stored.
      await _load();
      if (!mounted) return;
      setState(() => message = 'Deleted "${p.name}".');
    } catch (e) {
      if (mounted) setState(() => message = 'Delete failed: $e');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Widget _pathThumb(String path, VoidCallback onRemove) => Stack(
    children: [
      ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: CachedNetworkImage(
          imageUrl: path,
          width: 66,
          height: 66,
          fit: BoxFit.cover,
          // 66px thumb at 2x.
          memCacheWidth: 132,
          memCacheHeight: 132,
        ),
      ),
      Positioned(
        right: 3,
        top: 3,
        child: Semantics(
          button: true,
          label: 'Remove',
          child: GestureDetector(
            onTap: onRemove,
            child: Container(
              padding: const EdgeInsets.all(2),
              decoration: const BoxDecoration(
                color: Colors.black87,
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.close, size: 14, color: Colors.white),
            ),
          ),
        ),
      ),
    ],
  );

  // ---- admin route -------------------------------------------------------
  Widget _scaffold(Widget body) => Scaffold(
    backgroundColor: AppColors.bg,
    appBar: const SocialAppBar(title: 'Admin'),
    body: body,
  );

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return _scaffold(const Center(child: CircularProgressIndicator()));
    }

    final failed = message.toLowerCase().contains('fail');
    final messageColor = failed ? AppColors.red : AppColors.green;

    // Stock per product: available vs already claimed.
    final availCount = <String, int>{};
    final claimedCount = <String, int>{};
    for (final k in keys) {
      if (k.claimed) {
        claimedCount[k.productId] = (claimedCount[k.productId] ?? 0) + 1;
      } else {
        availCount[k.productId] = (availCount[k.productId] ?? 0) + 1;
      }
    }

    return _scaffold(
      Column(
        children: [
          // Segmented Pill Tabs
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
            decoration: const BoxDecoration(
              color: Colors.black,
              border: Border(bottom: BorderSide(color: AppColors.border)),
            ),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final (id, label) in const [
                    ('overview', 'Overview'),
                    ('products', 'Products'),
                    ('moderation', 'Moderation'),
                    ('broadcast', 'Broadcast'),
                  ]) ...[
                    if (id != 'overview') const SizedBox(width: 8),
                    GestureDetector(
                      onTap: () => setState(() => _tab = id),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: _tab == id ? AppColors.text : AppColors.surface,
                          borderRadius: BorderRadius.circular(AppRadius.pill),
                          border: Border.all(
                            color: _tab == id
                                ? Colors.transparent
                                : AppColors.border,
                          ),
                        ),
                        child: Text(
                          label,
                          style: TextStyle(
                            color: _tab == id ? Colors.black : AppColors.textDim,
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          if (message.isNotEmpty)
            Container(
              width: double.infinity,
              margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: messageColor.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: messageColor.withValues(alpha: 0.35)),
              ),
              child: Row(
                children: [
                  Icon(
                    failed ? Icons.error_outline : Icons.check_circle_outline,
                    size: 18,
                    color: messageColor,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      message,
                      style: TextStyle(
                        color: messageColor,
                        fontSize: 13,
                        height: 1.35,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
              children: [
                if (_tab == 'overview') ...[
                  // 2x2 Bento KPI Grid
                  Row(
                    children: [
                      _bentoKpi(
                        'Products',
                        '${products.length}',
                        'Active in Shop',
                        AppColors.primary,
                      ),
                      const SizedBox(width: 10),
                      _bentoKpi(
                        'Available Keys',
                        '${keys.where((k) => !k.claimed).length}',
                        'Ready to claim',
                        AppColors.green,
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      _bentoKpi(
                        'Muted Users',
                        '${mutedUsers.length}',
                        'Chat restricted',
                        AppColors.red,
                      ),
                      const SizedBox(width: 10),
                      _bentoKpi(
                        'Moderators',
                        '${moderators.length}',
                        'Active staff',
                        AppColors.gold,
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  const Text(
                    'KEYS IN STOCK',
                    style: TextStyle(
                      color: AppColors.textDim,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.6,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Column(
                      children: [
                        if (products.isEmpty)
                          const Text(
                            'No products yet.',
                            style: TextStyle(
                              color: AppColors.textDim,
                              fontSize: 13,
                            ),
                          ),
                        for (var i = 0; i < products.take(6).length; i++) ...[
                          if (i > 0) const SizedBox(height: 10),
                          Builder(
                            builder: (_) {
                              final p = products[i];
                              final avail = availCount[p.id] ?? 0;
                              final total = avail + (claimedCount[p.id] ?? 0);
                              final ratio = total == 0
                                  ? 0.0
                                  : (avail / total).clamp(0.0, 1.0);
                              return Row(
                                children: [
                                  SizedBox(
                                    width: 96,
                                    child: Text(
                                      p.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: AppColors.text,
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(4),
                                      child: LinearProgressIndicator(
                                        value: ratio,
                                        minHeight: 8,
                                        backgroundColor: AppColors.surfaceHigh,
                                        color: avail < 5
                                            ? AppColors.gold
                                            : AppColors.primary,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  SizedBox(
                                    width: 34,
                                    child: Text(
                                      '$avail',
                                      textAlign: TextAlign.right,
                                      style: const TextStyle(
                                        color: AppColors.textDim,
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ],
                              );
                            },
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  const Text(
                    'QUICK ACTIONS',
                    style: TextStyle(
                      color: AppColors.textDim,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.6,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      _quickTile(
                        '+ New Product',
                        'Add key or APK',
                        () => setState(() => _tab = 'products'),
                      ),
                      const SizedBox(width: 10),
                      _quickTile(
                        'Subscriptions',
                        'Review requests',
                        _manageSubscriptions,
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      _quickTile(
                        'Manage Mods',
                        'Roles & mutes',
                        _manageModerators,
                      ),
                      const SizedBox(width: 10),
                      _quickTile(
                        'Send Alert',
                        'Notify all users',
                        () => setState(() => _tab = 'broadcast'),
                      ),
                    ],
                  ),
                ],

                if (_tab == 'products') ...[
                  const Text(
                    'NEW PRODUCT',
                    style: TextStyle(
                      color: AppColors.textDim,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.6,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            for (final (t, label) in const [
                              ('key', 'License Key'),
                              ('apk', 'APK'),
                              ('file', 'File'),
                            ]) ...[
                              if (t != 'key') const SizedBox(width: 6),
                              Expanded(
                                child: GestureDetector(
                                  onTap: () => setState(() => productType = t),
                                  child: Container(
                                    height: 36,
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      color: productType == t
                                          ? AppColors.text
                                          : Colors.black,
                                      borderRadius: BorderRadius.circular(
                                        AppRadius.pill,
                                      ),
                                      border: Border.all(
                                        color: productType == t
                                            ? Colors.transparent
                                            : AppColors.border,
                                      ),
                                    ),
                                    child: Text(
                                      label,
                                      style: TextStyle(
                                        color: productType == t
                                            ? Colors.black
                                            : AppColors.textDim,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: productName,
                          textCapitalization: TextCapitalization.words,
                          decoration: const InputDecoration(
                            hintText: 'Product name',
                          ),
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: productCost,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            hintText: 'Cost (coins)',
                          ),
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: productDesc,
                          maxLines: 2,
                          textCapitalization: TextCapitalization.sentences,
                          decoration: const InputDecoration(
                            hintText: 'Description',
                          ),
                        ),
                        if (productType != 'key') ...[
                          const SizedBox(height: 10),
                          TextField(
                            controller: productLink,
                            decoration: const InputDecoration(
                              hintText: 'MediaFire link buyers will unlock',
                            ),
                          ),
                        ],
                        if (pickedPaths.isNotEmpty) ...[
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              for (final path in [...pickedPaths])
                                _pathThumb(
                                  path,
                                  () => setState(
                                    () => pickedPaths = pickedPaths
                                        .where((x) => x != path)
                                        .toList(),
                                  ),
                                ),
                            ],
                          ),
                        ],
                        const SizedBox(height: 12),
                        OutlinedButton(
                          onPressed: busy
                              ? null
                              : () async {
                                  final picked = await _pickImages();
                                  if (picked != null && picked.isNotEmpty) {
                                    setState(
                                      () => pickedPaths = [
                                        ...pickedPaths,
                                        ...picked,
                                      ],
                                    );
                                  }
                                },
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.text,
                            side: const BorderSide(color: AppColors.border),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(
                                AppRadius.pill,
                              ),
                            ),
                          ),
                          child: Text(
                            pickedPaths.isEmpty
                                ? '+ Add product images'
                                : 'Add more images (${pickedPaths.length})',
                          ),
                        ),
                        const SizedBox(height: 10),
                        SizedBox(
                          height: 44,
                          child: FilledButton(
                            onPressed: busy ? null : _addProduct,
                            style: FilledButton.styleFrom(
                              backgroundColor: AppColors.primary,
                              foregroundColor: Colors.white,
                              padding: EdgeInsets.zero,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(
                                  AppRadius.pill,
                                ),
                              ),
                            ),
                            child: const Text(
                              'Create Product',
                              style: TextStyle(fontWeight: FontWeight.w800),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    'ALL PRODUCTS (${products.length})',
                    style: const TextStyle(
                      color: AppColors.textDim,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.6,
                    ),
                  ),
                  const SizedBox(height: 10),
                  for (final p in products)
                    Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      p.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      '${p.cost} coins · ${p.isKey ? 'License Key' : p.type.toUpperCase()}',
                                      style: const TextStyle(
                                        color: AppColors.textDim,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.primary.withValues(
                                    alpha: 0.14,
                                  ),
                                  borderRadius: BorderRadius.circular(
                                    AppRadius.pill,
                                  ),
                                ),
                                child: Text(
                                  p.isKey
                                      ? '${availCount[p.id] ?? 0} in stock'
                                      : '${claimedCount[p.id] ?? 0} claimed',
                                  style: const TextStyle(
                                    color: AppColors.primary,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: SizedBox(
                                  height: 36,
                                  child: OutlinedButton(
                                    onPressed: busy
                                        ? null
                                        : () => _editProduct(p),
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: AppColors.text,
                                      side: const BorderSide(
                                        color: AppColors.border,
                                      ),
                                      padding: EdgeInsets.zero,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(
                                          AppRadius.pill,
                                        ),
                                      ),
                                    ),
                                    child: const Text(
                                      'Edit',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              if (p.isKey) ...[
                                const SizedBox(width: 8),
                                Expanded(
                                  child: SizedBox(
                                    height: 36,
                                    child: OutlinedButton(
                                      onPressed: busy
                                          ? null
                                          : () => _showKeys(p),
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor: AppColors.text,
                                        side: const BorderSide(
                                          color: AppColors.border,
                                        ),
                                        padding: EdgeInsets.zero,
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(
                                            AppRadius.pill,
                                          ),
                                        ),
                                      ),
                                      child: const Text(
                                        'Keys',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                              const SizedBox(width: 8),
                              Expanded(
                                child: SizedBox(
                                  height: 36,
                                  child: OutlinedButton(
                                    onPressed: busy
                                        ? null
                                        : () => _deleteProduct(p),
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: AppColors.red,
                                      side: BorderSide(
                                        color: AppColors.red.withValues(
                                          alpha: 0.35,
                                        ),
                                      ),
                                      padding: EdgeInsets.zero,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(
                                          AppRadius.pill,
                                        ),
                                      ),
                                    ),
                                    child: const Text(
                                      'Delete',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                ],

                if (_tab == 'moderation') ...[
                  const Text(
                    'BANNED WORDS',
                    style: TextStyle(
                      color: AppColors.textDim,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.6,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (bannedWords.isEmpty)
                          const Text(
                            'No banned words.',
                            style: TextStyle(
                              color: AppColors.textDim,
                              fontSize: 13,
                            ),
                          )
                        else
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              for (final w in bannedWords)
                                Chip(
                                  label: Text(
                                    w.word,
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                  backgroundColor: Colors.black,
                                  side: const BorderSide(
                                    color: AppColors.border,
                                  ),
                                  deleteIconColor: AppColors.red,
                                  onDeleted: busy
                                      ? null
                                      : () => _deleteBannedWord(w.id),
                                ),
                            ],
                          ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: bannedWordInput,
                                textCapitalization: TextCapitalization.none,
                                decoration: const InputDecoration(
                                  hintText: 'Word to ban',
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            SizedBox(
                              height: 44,
                              child: FilledButton(
                                onPressed: busy ? null : _addBannedWord,
                                style: FilledButton.styleFrom(
                                  backgroundColor: AppColors.primary,
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 18,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(
                                      AppRadius.pill,
                                    ),
                                  ),
                                ),
                                child: const Text('Add'),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  const Text(
                    'AUTO-MODERATION',
                    style: TextStyle(
                      color: AppColors.textDim,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.6,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Material(
                          type: MaterialType.transparency,
                          child: SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            title: const Text('Block links in chat'),
                            subtitle: const Text(
                              'Messages with links are deleted and sender is auto-muted.',
                              style: TextStyle(
                                color: AppColors.textDim,
                                fontSize: 12,
                              ),
                            ),
                            value: blockLinks,
                            onChanged: (v) => setState(() => blockLinks = v),
                          ),
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: muteHoursInput,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            hintText: 'Auto-mute duration (hours)',
                            suffixText: 'hours',
                          ),
                        ),
                        const SizedBox(height: 12),
                        SizedBox(
                          height: 44,
                          child: FilledButton(
                            onPressed: busy ? null : _saveModeration,
                            style: FilledButton.styleFrom(
                              backgroundColor: AppColors.primary,
                              foregroundColor: Colors.white,
                              padding: EdgeInsets.zero,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(
                                  AppRadius.pill,
                                ),
                              ),
                            ),
                            child: const Text(
                              'Save Settings',
                              style: TextStyle(fontWeight: FontWeight.w800),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    'MUTED USERS (${mutedUsers.length})',
                    style: const TextStyle(
                      color: AppColors.textDim,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.6,
                    ),
                  ),
                  const SizedBox(height: 10),
                  if (mutedUsers.isEmpty)
                    const Text(
                      'No muted users.',
                      style: TextStyle(color: AppColors.textDim, fontSize: 13),
                    ),
                  for (final u in mutedUsers)
                    Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  u.name.isNotEmpty ? u.name : u.email,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  u.email,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: AppColors.textDim,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          TextButton(
                            onPressed: busy ? null : () => _unmuteUser(u),
                            child: const Text('Unmute'),
                          ),
                        ],
                      ),
                    ),
                ],

                if (_tab == 'broadcast') ...[
                  const Text(
                    'NEW ANNOUNCEMENT',
                    style: TextStyle(
                      color: AppColors.textDim,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.6,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        TextField(
                          controller: announcementTitle,
                          maxLength: 120,
                          textCapitalization: TextCapitalization.sentences,
                          decoration: const InputDecoration(
                            hintText: 'Title (e.g. New stock: Panel v4.2)',
                            counterText: '',
                          ),
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: announcementBody,
                          maxLines: 3,
                          textCapitalization: TextCapitalization.sentences,
                          decoration: const InputDecoration(
                            hintText:
                                'Message shown in the app and push notification',
                          ),
                        ),
                        const SizedBox(height: 12),
                        SizedBox(
                          height: 44,
                          child: FilledButton(
                            onPressed: busy ? null : _sendAnnouncement,
                            style: FilledButton.styleFrom(
                              backgroundColor: AppColors.primary,
                              foregroundColor: Colors.white,
                              padding: EdgeInsets.zero,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(
                                  AppRadius.pill,
                                ),
                              ),
                            ),
                            child: const Text(
                              'Send Announcement',
                              style: TextStyle(fontWeight: FontWeight.w800),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    'LIVE ANNOUNCEMENTS (${announcements.length})',
                    style: const TextStyle(
                      color: AppColors.textDim,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.6,
                    ),
                  ),
                  const SizedBox(height: 10),
                  if (announcements.isEmpty)
                    const Text(
                      'No live announcements.',
                      style: TextStyle(color: AppColors.textDim, fontSize: 13),
                    ),
                  for (final a in announcements)
                    Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  a.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  a.body,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: AppColors.textDim,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          TextButton(
                            onPressed: busy
                                ? null
                                : () => _deleteAnnouncement(a),
                            style: TextButton.styleFrom(
                              foregroundColor: AppColors.red,
                            ),
                            child: const Text('Delete'),
                          ),
                        ],
                      ),
                    ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _bentoKpi(String label, String value, String sub, Color accent) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: const TextStyle(
                color: AppColors.textDim,
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              value,
              style: const TextStyle(
                color: AppColors.text,
                fontSize: 24,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              sub,
              style: TextStyle(
                color: accent,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _quickTile(String title, String sub, VoidCallback onTap) {
    return Expanded(
      child: Material(
        color: AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: AppColors.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: AppColors.text,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  sub,
                  style: const TextStyle(
                    color: AppColors.textDim,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
  }

class _Accordion extends StatefulWidget {
  const _Accordion({
    required this.title,
    required this.icon,
    required this.child,
  });

  final String title;
  final IconData icon;
  final Widget child;

  @override
  State<_Accordion> createState() => _AccordionState();
}

class _AccordionState extends State<_Accordion> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.border)),
      ),
      child: Column(
        children: [
          InkWell(
            onTap: () => setState(() => _expanded = !_expanded),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      widget.title,
                      style: TextStyle(
                        color: _expanded ? AppColors.primary : AppColors.text,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  AnimatedRotation(
                    turns: _expanded ? 0.25 : 0,
                    duration: const Duration(milliseconds: 160),
                    child: const Icon(
                      Icons.chevron_right_rounded,
                      size: 22,
                      color: AppColors.textDim,
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (_expanded)
            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: widget.child,
            ),
        ],
      ),
    );
  }
}
