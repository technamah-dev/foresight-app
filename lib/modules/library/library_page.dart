enum LibraryPage { saved, inbox, rules }

enum WatchlistOrder {
  newest('library.sort_newest'),
  oldest('library.sort_oldest'),
  title('library.sort_title');

  WatchlistOrder(this.label);
  final String label;
}
