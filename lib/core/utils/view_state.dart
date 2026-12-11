import 'package:foresight/core/errors/app_failure.dart';

sealed class ViewState<T> {
  const ViewState();
}

final class ViewIdle<T> extends ViewState<T> {
  const ViewIdle();
}

final class ViewLoading<T> extends ViewState<T> {
  const ViewLoading();
}

final class ViewData<T> extends ViewState<T> {
  const ViewData(this.data);

  final T data;
}

final class ViewEmpty<T> extends ViewState<T> {
  const ViewEmpty();
}

final class ViewFailure<T> extends ViewState<T> {
  const ViewFailure(this.failure);

  final AppFailure failure;
}
