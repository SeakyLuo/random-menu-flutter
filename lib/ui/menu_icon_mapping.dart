part of 'menu_icon.dart';

enum _Glyph {
  random,
  dice,
  cutlery,
  reset,
  circle,
  funnel,
  list,
  book,
  bookFilled,
  shop,
  shopFilled,
  person,
  personFilled,
  bowl,
  menu,
  menuFilled,
  filter,
  search,
  searchOff,
  heart,
  heartFilled,
  plus,
  minus,
  photo,
  photoStack,
  brokenPhoto,
  back,
  next,
  chevronDown,
  chevronUp,
  close,
  check,
  checkCircle,
  trash,
  broom,
  edit,
  note,
  blocked,
  appearance,
  sparkle,
  export,
  import,
  archive,
  link,
  calendar,
  pin,
  clock,
  sort,
  more,
  people,
  chart,
  camera,
  crop,
  drag,
  dragDots,
  eye,
  eyeOff,
  copy,
  arrowUp,
  arrowDown,
  visitsDescending,
  priceDescending,
  plusCircle,
  minusCircle,
  tag,
  tagAdd,
  hourglass,
  merge,
  split,
}

_Glyph _glyphFor(IconData icon) => switch (icon) {
  Icons.casino || Icons.casino_outlined => _Glyph.dice,
  Icons.shuffle || Icons.shuffle_rounded => _Glyph.random,
  Icons.radio_button_unchecked => _Glyph.circle,
  Icons.restart_alt => _Glyph.reset,
  Icons.format_list_bulleted => _Glyph.list,
  Icons.filter_alt_outlined => _Glyph.funnel,
  Icons.menu_book => _Glyph.bookFilled,
  Icons.menu_book_outlined => _Glyph.book,
  Icons.storefront => _Glyph.shopFilled,
  Icons.storefront_outlined => _Glyph.shop,
  Icons.person_outline_rounded => _Glyph.person,
  Icons.person_rounded => _Glyph.personFilled,
  Icons.person_outline || Icons.person => _Glyph.person,
  Icons.ramen_dining_outlined ||
  Icons.ramen_dining_rounded ||
  Icons.soup_kitchen_outlined ||
  Icons.restaurant_menu ||
  Icons.restaurant_outlined ||
  Icons.restaurant_rounded => _Glyph.bowl,
  Icons.restaurant => _Glyph.cutlery,
  Icons.list_alt => _Glyph.menuFilled,
  Icons.receipt_long_outlined || Icons.list_alt_outlined => _Glyph.menu,
  Icons.filter_alt ||
  Icons.tune_rounded ||
  Icons.filter_alt_off_outlined ||
  Icons.filter_list ||
  Icons.filter_list_rounded => _Glyph.filter,
  Icons.search => _Glyph.search,
  Icons.search_off || Icons.search_off_outlined => _Glyph.searchOff,
  Icons.favorite_border || Icons.favorite_outline => _Glyph.heart,
  Icons.favorite => _Glyph.heartFilled,
  Icons.add || Icons.add_rounded => _Glyph.plus,
  Icons.remove => _Glyph.minus,
  Icons.add_photo_alternate_outlined ||
  Icons.photo_outlined ||
  Icons.photo_library_outlined ||
  Icons.image_outlined ||
  Icons.photo_library => _Glyph.photo,
  Icons.collections_outlined => _Glyph.photoStack,
  Icons.broken_image_outlined => _Glyph.brokenPhoto,
  Icons.arrow_back || Icons.arrow_back_rounded => _Glyph.back,
  Icons.chevron_right ||
  Icons.skip_next_rounded ||
  Icons.arrow_forward ||
  Icons.arrow_forward_rounded => _Glyph.next,
  Icons.expand_more => _Glyph.chevronDown,
  Icons.expand_less => _Glyph.chevronUp,
  Icons.close || Icons.close_rounded => _Glyph.close,
  Icons.check || Icons.done => _Glyph.check,
  Icons.check_circle_outline_rounded ||
  Icons.check_circle_outline ||
  Icons.check_circle => _Glyph.checkCircle,
  Icons.cleaning_services_outlined => _Glyph.broom,
  Icons.delete_outline ||
  Icons.delete_outline_rounded ||
  Icons.delete => _Glyph.trash,
  Icons.edit_outlined || Icons.edit => _Glyph.edit,
  Icons.edit_note ||
  Icons.notes ||
  Icons.note_outlined ||
  Icons.description_outlined => _Glyph.note,
  Icons.do_not_disturb_alt_outlined || Icons.block => _Glyph.blocked,
  Icons.palette_outlined || Icons.brightness_6_outlined => _Glyph.appearance,
  Icons.auto_awesome_outlined || Icons.auto_awesome => _Glyph.sparkle,
  Icons.ios_share_rounded ||
  Icons.ios_share ||
  Icons.share_outlined ||
  Icons.share ||
  Icons.upload_outlined => _Glyph.export,
  Icons.file_download_outlined ||
  Icons.download_outlined ||
  Icons.download => _Glyph.import,
  Icons.inventory_2_outlined ||
  Icons.folder_outlined ||
  Icons.backup_outlined => _Glyph.archive,
  Icons.link => _Glyph.link,
  Icons.date_range_outlined ||
  Icons.calendar_month_outlined ||
  Icons.calendar_today_outlined ||
  Icons.event_outlined => _Glyph.calendar,
  Icons.place_outlined || Icons.location_on_outlined => _Glyph.pin,
  Icons.history ||
  Icons.history_rounded ||
  Icons.schedule ||
  Icons.access_time => _Glyph.clock,
  Icons.sort ||
  Icons.sort_rounded ||
  Icons.swap_vert ||
  Icons.sort_by_alpha => _Glyph.sort,
  Icons.more_vert || Icons.more_horiz => _Glyph.more,
  Icons.people_outline ||
  Icons.group_outlined ||
  Icons.people ||
  Icons.groups_outlined => _Glyph.people,
  Icons.bar_chart ||
  Icons.bar_chart_outlined ||
  Icons.insights_outlined ||
  Icons.analytics_outlined => _Glyph.chart,
  Icons.camera_alt_outlined ||
  Icons.photo_camera_outlined ||
  Icons.camera_alt => _Glyph.camera,
  Icons.crop || Icons.crop_free || Icons.crop_square => _Glyph.crop,
  Icons.drag_handle || Icons.reorder => _Glyph.drag,
  Icons.drag_indicator => _Glyph.dragDots,
  Icons.visibility_outlined || Icons.visibility => _Glyph.eye,
  Icons.visibility_off_outlined || Icons.visibility_off => _Glyph.eyeOff,
  Icons.copy || Icons.content_copy => _Glyph.copy,
  Icons.arrow_upward || Icons.arrow_upward_rounded => _Glyph.arrowUp,
  Icons.signal_cellular_alt => _Glyph.visitsDescending,
  Icons.currency_yen => _Glyph.priceDescending,
  Icons.arrow_downward || Icons.arrow_downward_rounded => _Glyph.arrowDown,
  Icons.add_circle_outline => _Glyph.plusCircle,
  Icons.remove_circle_outline => _Glyph.minusCircle,
  Icons.label_outline => _Glyph.tag,
  Icons.new_label_outlined => _Glyph.tagAdd,
  Icons.hourglass_top => _Glyph.hourglass,
  Icons.call_merge => _Glyph.merge,
  Icons.call_split => _Glyph.split,
  _ => throw ArgumentError('Missing MenuIcon drawing for ${icon.codePoint}'),
};
