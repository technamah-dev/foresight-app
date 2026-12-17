import 'package:foresight/app/formatters.dart';
import 'package:foresight/data/models/alert.dart';
import 'package:foresight/data/models/price.dart';
import 'package:get/get.dart';

/// What an alert watches, in words: "Big price moves", "Yes at 60 or more".
String alertLabel(AlertType type, {Price? threshold}) => switch (type) {
  AlertType.priceMove => 'alerts.type.price_move'.tr,
  AlertType.result => 'alerts.type.result'.tr,
  AlertType.closingSoon => 'alerts.type.closing_soon'.tr,
  AlertType.priceAbove => 'alerts.type.price_above'.trParams(<String, String>{
    'price': threshold == null ? '' : Formatters.price(threshold),
  }),
  AlertType.priceBelow => 'alerts.type.price_below'.trParams(<String, String>{
    'price': threshold == null ? '' : Formatters.price(threshold),
  }),
};
