import 'package:flower_app/core/base/base_response.dart';
import 'package:flower_app/core/constants/app_string.dart';
import 'package:flower_app/features/cart/domain/entities/cart_entity.dart';
import 'package:flower_app/features/cart/domain/repo/cart_repo.dart';
import 'package:flower_app/features/cart/domain/use_cases/cart_use_cases.dart';
import 'package:flower_app/features/cart/presentation/view/screen/confirmation_screen.dart';
import 'package:flower_app/features/cart/presentation/view_model/cart_event.dart';
import 'package:flower_app/features/cart/presentation/view_model/cart_view_model.dart';
import 'package:flower_app/features/payment/presentation/view/screens/payment_screen.dart';
import 'package:flower_app/features/payment/presentation/view_model/payment_event.dart';
import 'package:flower_app/features/payment/presentation/view_model/paymeny_view_model.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

class _FakeCartRepo implements CartRepo {
  @override
  Future<BaseResponse<CartEntity>> addItem({
    required String productId,
    int quantity = 1,
  }) async {
    return const SuccessResponse(CartEntity.empty());
  }

  @override
  Future<BaseResponse<CartEntity>> checkoutDetails({required String cartId}) async {
    return const SuccessResponse(CartEntity.empty());
  }

  @override
  Future<BaseResponse<CartEntity>> getCart() async {
    return const SuccessResponse(CartEntity.empty());
  }

  @override
  Future<BaseResponse<DeliveryEstimateEntity>> estimateDelivery({
    required String addressId,
    required String cartId,
  }) async {
    return const SuccessResponse(DeliveryEstimateEntity());
  }

  @override
  Future<BaseResponse<OrderEntity>> placeOrder({
    required String idempotencyKey,
    required String cartId,
    required String addressId,
    required bool isGift,
    String? recipientName,
    String? recipientPhone,
    required String paymentMethod,
    String? paymentGateway,
  }) async {
    return const SuccessResponse(OrderEntity());
  }

  @override
  Future<BaseResponse<PaymentCheckoutEntity>> createPaymentCheckout({
    required String orderId,
    required double amountTotal,
    required String currency,
  }) async {
    return const SuccessResponse(
      PaymentCheckoutEntity(
        checkoutUrl: 'https://checkout.stripe.com/test',
        stripeSessionId: 'cs_test',
        paymentAttemptId: 'attempt_123',
      ),
    );
  }

  @override
  Future<BaseResponse<CartEntity>> removeItem({required String itemId}) async {
    return const SuccessResponse(CartEntity.empty());
  }

  @override
  Future<BaseResponse<CartEntity>> updateItem({
    required String itemId,
    required int quantity,
  }) async {
    return const SuccessResponse(CartEntity.empty());
  }
}


class _FakeCartViewModel extends CartViewModel {
  _FakeCartViewModel()
      : super(
          GetCartUseCase(_FakeCartRepo()),
          AddCartItemUseCase(_FakeCartRepo()),
          UpdateCartItemUseCase(_FakeCartRepo()),
          RemoveCartItemUseCase(_FakeCartRepo()),
        );

  @override
  Future<void> doEvent(CartEvent event) async {}
}

void main() {
  testWidgets('success payment goes to confirmation screen with order id',
      (tester) async {
    final paymentViewModel = PaymentViewModel();
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (_, __) => const SizedBox(),
        ),
        GoRoute(
          path: '/payment',
          builder: (_, __) => MultiBlocProvider(
            providers: [
              BlocProvider<CartViewModel>(create: (_) => _FakeCartViewModel()),
              BlocProvider<PaymentViewModel>.value(value: paymentViewModel),
            ],
            child: const PaymentView(orderId: 'order_123'),
          ),
        ),
        GoRoute(
          path: '/confirmation',
          builder: (_, state) => ConfirmationScreen(
            orderId: state.extra as String?,
          ),
        ),
      ],
    );

    await tester.pumpWidget(
      ScreenUtilInit(
        designSize: const Size(390, 844),
        builder: (_, child) => MaterialApp.router(routerConfig: router),
      ),
    );
    router.go('/payment');
    await tester.pumpAndSettle();

    paymentViewModel.doEvent(
      const StartPayment(
        sessionUrl: 'https://checkout.stripe.com/c/pay/test',
        successUrl: 'https://ahmedusama29.github.io/SuccessPage/success.html',
        cancelUrl: 'https://ahmedusama29.github.io/CancelPage/cancel.html',
      ),
    );
    await tester.pump();

    paymentViewModel.doEvent(const PaymentSuccess());
    await tester.pumpAndSettle();

    expect(find.text(AppString.orderPlacedSuccess), findsOneWidget);
  });

  testWidgets('cancelled payment does not open confirmation screen',
      (tester) async {
    final paymentViewModel = PaymentViewModel();
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (_, __) => const SizedBox(),
        ),
        GoRoute(
          path: '/payment',
          builder: (_, __) => MultiBlocProvider(
            providers: [
              BlocProvider<CartViewModel>(create: (_) => _FakeCartViewModel()),
              BlocProvider<PaymentViewModel>.value(value: paymentViewModel),
            ],
            child: const PaymentView(orderId: 'order_123'),
          ),
        ),
        GoRoute(
          path: '/confirmation',
          builder: (_, state) => ConfirmationScreen(
            orderId: state.extra as String?,
          ),
        ),
      ],
    );

    await tester.pumpWidget(
      ScreenUtilInit(
        designSize: const Size(390, 844),
        builder: (_, child) => MaterialApp.router(routerConfig: router),
      ),
    );
    router.go('/payment');
    await tester.pumpAndSettle();

    paymentViewModel.doEvent(
      const StartPayment(
        sessionUrl: 'https://checkout.stripe.com/c/pay/test',
        successUrl: 'https://ahmedusama29.github.io/SuccessPage/success.html',
        cancelUrl: 'https://ahmedusama29.github.io/CancelPage/cancel.html',
      ),
    );
    await tester.pump();

    paymentViewModel.doEvent(const PaymentCancelled());
    await tester.pumpAndSettle();

    expect(find.text(AppString.orderPlacedSuccess), findsNothing);
    expect(find.byType(PaymentView), findsOneWidget);
  });
}
