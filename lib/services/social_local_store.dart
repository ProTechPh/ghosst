import 'package:flutter/foundation.dart';

import 'models.dart';

/// Shared in-session store for Reposts and Bookmarks so the Profile tabs
/// immediately reflect actions taken in the Home feed.
class SocialLocalStore {
  SocialLocalStore._();

  static final ValueNotifier<int> revision = ValueNotifier<int>(0);
  static final Map<String, Reel> _reposts = {};
  static final Map<String, Reel> _bookmarks = {};

  static List<Reel> get reposts => _reposts.values.toList(growable: false);
  static List<Reel> get bookmarks => _bookmarks.values.toList(growable: false);

  static bool isReposted(String id) => _reposts.containsKey(id);
  static bool isBookmarked(String id) => _bookmarks.containsKey(id);

  static bool toggleRepost(Reel reel) {
    final added = !_reposts.containsKey(reel.id);
    if (added) {
      _reposts[reel.id] = reel;
    } else {
      _reposts.remove(reel.id);
    }
    revision.value++;
    return added;
  }

  static bool toggleBookmark(Reel reel) {
    final added = !_bookmarks.containsKey(reel.id);
    if (added) {
      _bookmarks[reel.id] = reel;
    } else {
      _bookmarks.remove(reel.id);
    }
    revision.value++;
    return added;
  }
}
