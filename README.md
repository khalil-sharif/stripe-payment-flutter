# stripe-payment-flutter

A production-ready Stripe payment integration for Flutter: Payment Sheet, a
custom card form, Apple Pay, Google Pay, subscriptions, saved cards, promo
codes and transaction history — built on Clean Architecture with `flutter_bloc`.

[![Flutter](https://img.shields.io/badge/Flutter-3.24+-02569B?logo=flutter)](https://flutter.dev)
[![Dart](https://img.shields.io/badge/Dart-3.5+-0175C2?logo=dart)](https://dart.dev)
[![Stripe](https://img.shields.io/badge/flutter__stripe-11.x-635BFF?logo=stripe)](https://pub.dev/packages/flutter_stripe)
[![License](https://img.shields.io/badge/license-MIT-black)](LICENSE)

---

## Screenshots

| Checkout | Payment Sheet | Success | Plans |
|---|---|---|---|
| _(screenshot placeholder)_ | _(screenshot placeholder)_ | _(screenshot placeholder)_ | _(screenshot placeholder)_ |

| Saved cards | Add card | History | Receipt |
|---|---|---|---|
| _(screenshot placeholder)_ | _(screenshot placeholder)_ | _(screenshot placeholder)_ | _(screenshot placeholder)_ |

---

## The one rule this architecture is built around

**The app never calls `api.stripe.com`, and never holds a secret key.**

Every Stripe operation goes `App → your backend → Stripe`. Card details are
captured by Stripe's own native views (`CardFormField`, Payment Sheet) and are
tokenised on-device — a raw card number never enters this app's widget tree,
memory, or logs.

This is what keeps you in **PCI-DSS SAQ A**, the lightest compliance tier. The
moment your Dart code touches a PAN, or your app carries an `sk_live_…` key,
that changes — and no amount of care elsewhere buys it back.

```mermaid
flowchart LR
    subgraph device["📱 Flutter app"]
        UI[Checkout UI]
        BLOC[PaymentBloc]
        SDK[Stripe SDK<br/>native card views]
    end
    subgraph server["🖥️ Your backend"]
        API[REST API<br/>holds sk_live_…]
    end
    subgraph stripe["💳 Stripe"]
        S[Stripe API]
        WH[Webhooks]
    end

    UI --> BLOC
    BLOC -->|"1 - POST /create-payment-intent<br/>(amount, currency, coupon)"| API
    API -->|2 - creates PaymentIntent| S
    S -->|3 - clientSecret + ephemeralKey| API
    API -->|4 - clientSecret| BLOC
    BLOC -->|5 - initPaymentSheet| SDK
    SDK -->|"6 - card data (never via us)"| S
    S -->|7 - payment_intent.succeeded| WH
    WH -->|8 - fulfil order| API

    style device fill:#e3f2fd,stroke:#1976d2
    style server fill:#f3e5f5,stroke:#7b1fa2
    style stripe fill:#ede7f6,stroke:#635BFF
```

**Step 8 is the one people skip.** Fulfil the order on the `payment_intent.succeeded`
webhook, not on the client's success screen. A client can be killed, lose
network, or be tampered with between the charge and the callback — the webhook
is the only report of truth you control.

---

## Payment Sheet flow

```mermaid
sequenceDiagram
    autonumber
    participant U as User
    participant A as PaymentBloc
    participant B as Backend
    participant S as Stripe

    U->>A: Opens checkout
    A->>B: POST /create-payment-intent {amount, currency, coupon}
    B->>B: Recompute the real total server-side
    B->>S: paymentIntents.create()
    S-->>B: clientSecret
    B-->>A: {clientSecret, ephemeralKey, customerId}
    A->>S: initPaymentSheet(...)
    U->>A: Taps "Pay $271.16"
    A->>S: presentPaymentSheet()
    S-->>U: Native sheet (card / Apple Pay / Google Pay / saved cards)
    alt 3D Secure required
        S-->>U: Bank challenge
        U->>S: Authenticates
    end
    alt Success
        S-->>A: success
        A->>B: GET /transactions/{id}
        B-->>A: Receipt
        A-->>U: PaymentSuccess
        S->>B: webhook payment_intent.succeeded
        B->>B: Fulfil the order (authoritative)
    else Declined
        S-->>A: StripeException(card_declined)
        A-->>U: PaymentFailed — "Your card was declined."
    else Dismissed
        S-->>A: StripeException(Canceled)
        A-->>U: PaymentCanceled (not an error)
    end
```

---

## Architecture

```
lib/
├── core/
│   ├── constants/      app_config.dart (--dart-define), app_constants.dart
│   ├── errors/         failures.dart, stripe_error_mapper.dart
│   ├── network/        api_client.dart, auth_interceptor.dart
│   ├── router/         app_router.dart (go_router)
│   └── utils/          currency_formatter.dart, card_validator.dart
├── features/
│   ├── payment/        bloc/ screens/ widgets/   — sheet, card form, promo, success
│   ├── subscription/   bloc/ screens/ widgets/   — plans, manage, proration
│   ├── methods/        bloc/ screens/ widgets/   — saved cards, wallets
│   └── history/        bloc/ screens/ widgets/   — transactions, receipts, filters
├── services/           stripe_service.dart, payment_api_service.dart
├── shared/             models/ theme/ widgets/ screens/
├── di/                 service_locator.dart (get_it)
└── main.dart
```

**Dependency direction:** `screens → bloc → services → core`. Nothing flows back
up. `StripeService` is an abstract class, so BLoCs never touch `Stripe.instance`
and every test fakes the SDK at that one seam.

**Error handling:** services translate `StripeException` into a `Failure` via
`StripeErrorMapper` at the boundary. No raw SDK exception reaches a BLoC, and
no `Failure.message` is unsafe to show a customer.

### State management

| BLoC | Events | States |
|---|---|---|
| `PaymentBloc` | `InitializePayment`, `PresentPaymentSheet`, `ProcessCardPayment`, `ProcessPlatformPay`, `ApplyPromoCode`, `RemovePromoCode`, `RetryPayment` | `PaymentInitial`, `PaymentLoading`, `PaymentSheetReady`, `PaymentProcessing`, `PaymentSuccess`, `PaymentFailed`, `PaymentCanceled` |
| `SubscriptionBloc` | `LoadPlans`, `LoadActiveSubscription`, `Subscribe`, `CancelSubscription`, `ResumeSubscription`, `PreviewPlanChange`, `ChangePlan`, `SelectPlan` | `SubscriptionInitial`, `SubscriptionLoading`, `SubscriptionLoaded`, `SubscriptionActionSuccess`, `SubscriptionError` |
| `PaymentMethodsBloc` | `LoadMethods`, `AddMethod`, `RemoveMethod`, `SetDefaultMethod` | `PaymentMethodsInitial`, `PaymentMethodsLoading`, `PaymentMethodsLoaded`, `PaymentMethodsError` |
| `TransactionsBloc` | `LoadTransactions`, `LoadMoreTransactions`, `FilterTransactions`, `ClearFilters` | `TransactionsInitial`, `TransactionsLoading`, `TransactionsLoaded`, `TransactionsError` |

---

## Getting started

### 1. Generate the platform folders

`android/` and `ios/` are not committed:

```bash
flutter create . --platforms=android,ios --org com.example
flutter pub get
```

Then follow **[docs/platform-setup.md](docs/platform-setup.md)** — Apple Pay and
3D Secure on Android both need manual steps, and both fail *silently* without
them.

### 2. Configure keys

```bash
cp .env.example .env
# edit .env: STRIPE_PUBLISHABLE_KEY=pk_test_…, API_BASE_URL=…
./scripts/run_dev.sh
```

Config is compile-time via `--dart-define`, read by `AppConfig`. There is no
runtime `.env` parsing and no key in source control. `AppConfig.validate()`
fails at startup — not mid-checkout — if the key is missing, and refuses a
`pk_test_` key when `STRIPE_ENV=production`.

> Only the **publishable** key (`pk_…`) belongs in the app. It is designed to be
> public. The **secret** key (`sk_…`) belongs only on your backend; anyone
> holding it can charge your account at will. `run_dev.sh` rejects an `sk_` key
> outright.

### 3. Backend contract

The app expects these endpoints:

| Method | Endpoint | Returns |
|---|---|---|
| `POST` | `/create-payment-intent` | `{clientSecret, paymentIntentId, ephemeralKey, customerId, amount, currency}` |
| `POST` | `/confirm-payment-intent` | `{clientSecret, status}` — `status: requires_action` triggers 3DS |
| `POST` | `/create-setup-intent` | `{clientSecret, setupIntentId}` |
| `POST` | `/validate-coupon` | `{code, discountAmount, currency, percentOff}` |
| `GET` | `/subscription/plans` | `{data: [Plan]}` |
| `GET` | `/subscription/active` | `{subscription: ActiveSubscription \| null}` |
| `POST` | `/subscription/subscribe` | PaymentIntent, or `{}` when a trial needs no payment |
| `POST` | `/subscription/cancel` | `ActiveSubscription` |
| `POST` | `/subscription/change-plan` (+ `/preview`) | `ActiveSubscription` / `ProrationPreview` |
| `GET`/`POST`/`DELETE` | `/payment-methods` | `{data: [SavedPaymentMethod]}` |
| `GET` | `/transactions` | `{data: [Transaction]}` |

Two rules your backend must hold:

1. **Recompute the amount server-side.** The client sends `amount`, but only so
   you can reject a mismatch. If you trust it, someone buys a laptop for $0.01.
2. **Derive the customer from the session token**, never from a client-supplied
   `customerId` — otherwise a client can pay from, or read, another customer's
   account.

### 4. Webhooks

```bash
stripe listen --forward-to localhost:8080/webhooks/stripe
```

Handle at minimum: `payment_intent.succeeded`, `payment_intent.payment_failed`,
`invoice.paid`, `invoice.payment_failed`, `customer.subscription.updated`,
`customer.subscription.deleted`. Verify the signature with your webhook secret
and return 2xx quickly.

---

## Test cards

Any future expiry, any 3-digit CVC (4 for Amex), any postcode.

| Number | Behaviour |
|---|---|
| `4242 4242 4242 4242` | Succeeds |
| `4000 0025 0000 3155` | Requires 3D Secure — **test this one** |
| `4000 0000 0000 3220` | 3D Secure 2, always challenges |
| `4000 0000 0000 9995` | Declined — `insufficient_funds` |
| `4000 0000 0000 0002` | Declined — `generic_decline` |
| `4000 0000 0000 0069` | Declined — `expired_card` |
| `4000 0000 0000 0127` | Declined — `incorrect_cvc` |
| `4000 0000 0000 0119` | Declined — `processing_error` |
| `4000 0000 0000 0341` | Attaches, then fails on charge |
| `5555 5555 5555 4444` | Mastercard, succeeds |
| `3782 822463 10005` | Amex, succeeds |

Full list: [stripe.com/docs/testing](https://stripe.com/docs/testing).

---

## Error handling

`StripeErrorMapper` maps Stripe's `code`/`decline_code` to messages written for
customers, not developers:

| Stripe code | Shown to the user |
|---|---|
| `card_declined` | Your card was declined. Contact your bank or try a different card. |
| `expired_card` | Your card has expired. Try a different card. |
| `incorrect_cvc` | Your card's security code is incorrect. |
| `insufficient_funds` | Your card has insufficient funds. Try a different payment method. |
| `authentication_required` | This payment requires additional authentication from your bank. |
| `processing_error` | An error occurred while processing your card. Please try again. |

Mapping on the **code** rather than Stripe's own `message` matters: their text
targets developers and can leak internals. Errors also carry `isRetryable`, so
a "Retry" action only appears when retrying could actually work — a `lost_card`
never gets one.

---

## Money handling

Amounts are **integer minor units** everywhere (`$10.50` → `1050`). Doubles are
never used to carry money.

`CurrencyFormatter` is the only place conversion happens, because zero-decimal
currencies (JPY, KRW, VND…) have no minor unit: `¥1000` is `1000`, not
`100000`. Treating them uniformly is a 100× error in one direction or the
other — the kind that only shows up once a Japanese customer tries to pay.

---

## Testing

```bash
flutter test
flutter test --coverage && genhtml coverage/lcov.info -o coverage/html
```

Unit tests cover BLoC transitions, error mapping, currency and card validation,
and coupon totals; widget tests cover the checkout flow, card form validation,
plan selection and the transaction list. The Stripe SDK is faked at the
`StripeService` seam with `mocktail`, so no test touches the network.

---

## Notes

- **No code generation.** Models are hand-written `Equatable` classes with
  `fromJson`, so the repo analyzes and tests clean without a `build_runner`
  step. `freezed`/`json_serializable` remain in `dev_dependencies` if you'd
  rather generate them.
- **Delayed payment methods** are off by default. Methods like SEPA settle
  *after* the sheet closes; enabling them means the success screen would
  promise "paid" for a payment that can still fail. Turn them on only once
  webhook-driven fulfilment is in place.

## License

MIT — see [LICENSE](LICENSE).
