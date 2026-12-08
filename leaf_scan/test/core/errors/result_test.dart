// test/core/errors/result_test.dart
import 'package:flutter_test/flutter_test.dart';
import 'package:leaf_scan/core/errors/failures.dart';
import 'package:leaf_scan/core/errors/result.dart';

/// بيستخدم نفس الـ switch اللي هيستخدمه الـ Cubit.
String describe(Result<int> result) => switch (result) {
  Ok(:final value) => 'ok:$value',
  Err(:final failure) => 'err:${failure.runtimeType}',
};

void main() {
  test('Ok بيحمل القيمة ويتفك بالـ pattern matching', () {
    expect(describe(const Ok(5)), 'ok:5');
  });

  test('Err بيحمل الـ Failure ويتفك بالـ pattern matching', () {
    expect(describe(const Err<int>(UnknownFailure())), 'err:UnknownFailure');
  });

  test('Ok و Err الاتنين من نوع Result', () {
    expect(const Ok(1), isA<Result<int>>());
    expect(const Err<int>(UnknownFailure()), isA<Result<int>>());
  });
}
