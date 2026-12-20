import 'failures.dart';

/// Outcome of a local (synchronous) controller action.
sealed class Result<T> {
  const Result();
  const factory Result.ok(T value) = Ok<T>;
  const factory Result.fail(AppFailure failure) = Fail<T>;

  bool get isOk => this is Ok<T>;
  T? get valueOrNull => switch (this) { Ok(:final value) => value, Fail() => null };
  AppFailure? get failureOrNull => switch (this) { Ok() => null, Fail(:final failure) => failure };
}

final class Ok<T> extends Result<T> {
  const Ok(this.value);
  final T value;
}

final class Fail<T> extends Result<T> {
  const Fail(this.failure);
  final AppFailure failure;
}
