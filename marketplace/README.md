# MDC Marketplace — architecture and activation plan

This directory defines the secure marketplace foundation. The public GitHub Pages storefront remains a catalogue only. Purchases, seller balances, downloads, resale transfers and payouts must not be simulated in browser JavaScript or localStorage.

## Public website and creator area
- The public homepage (`index.html`) is the marketing storefront: its first product-focused section must show only published, genuinely available products.
- Product creation, ZIP submission and listing management must never replace the public homepage or appear as the default landing page.
- Creator tools belong in a separate authenticated creator dashboard (for example, `/creator/` or a dedicated application route) and must be visible only after backend authentication and seller onboarding.
- Draft, pending-review, rejected, sold, paused and upcoming products must not be presented as purchasable published products. The catalogue may show clearly labelled upcoming items only on its dedicated catalogue page if desired.
- When the backend is connected, the homepage and catalogue should read approved active listings from a public, read-only API view. Never expose private ZIP object keys, seller data, payment state or wallet information in public responses.
- Until that API exists, the homepage may show only manually maintained, verified published products; it must not invent listings or imply that creator submissions and sales are live.

## Creator interface prototype
- `creator-login.html` is the separate creator sign-in entry point.
- `creator.html` is a structured listing-preparation form covering product details, pricing, demo URL, icon, screenshots, complete ZIP, asset inventory, licence and rights declarations.
- The form currently performs only local validation/preview. It does not upload files, create accounts, publish listings or accept payments.
- FaucetPay Merchant access is not treated as user authentication. Do not request FaucetPay passwords, PINs, API keys or recovery phrases. A verified identity flow would require a documented provider-supported authentication method or a separate secure account system.

## Buyer identity without mandatory registration
- Buyers should be able to complete checkout as guests; do not force a traditional profile before payment.
- After a payment webhook is verified, the backend creates a minimal buyer record automatically and issues a private, high-entropy purchase-access token or sends a secure receipt/recovery link. The buyer can access eligible downloads and receipts without a password-based account.
- Device/browser recognition may be used only as a convenience signal (for example, a secure, HttpOnly, SameSite cookie). It is not reliable identity proof: cookies can be deleted, browsers reset, devices shared or replaced, and private browsing blocks persistence. Never use invasive fingerprinting as the sole authentication or ownership mechanism.
- Provide a secure recovery path using the payment receipt/reference plus verified email or another controlled recovery challenge. Never expose downloads based only on IP address or device fingerprint.
- Optional passkey/account setup can be offered later for buyers who want cross-device access. Purchase ownership remains server-side and tied to the verified transaction, not to a device.

## Marketplace rules
- A creator may submit an original model and declare its authorship and included third-party assets.
- A buyer may resell a purchased model only when the original licence explicitly grants resale/transfer rights. Purchase alone does not grant resale rights.
- Every exclusive listing represents one transferable ownership/licence slot. A successful sale atomically closes the listing and transfers the slot to the buyer. It must not remain publicly purchasable.
- Re-listing is allowed only when the seller owns the current transferable slot and has no conflicting rights or copies contrary to the listing's exclusivity terms.
- An identical SHA-256 fingerprint is a strong duplicate signal, not proof of infringement. Similarity checks and human review are required; creators can submit evidence and appeal.
- A valid buyer receives a private download entitlement for 7 days after purchase. Expiry disables the download endpoint, not legal ownership or the audit record. Never delete the source archive automatically.
- Proposed MDC commission: 10% of resale price, configurable and disclosed before listing. Fees, network costs, refunds and chargebacks must be accounted for explicitly.
- Seller proceeds remain pending until payment is confirmed and any fraud/refund hold has elapsed. Only settled ledger funds may be requested for payout.

## Required production components
1. Authenticated backend with verified email and seller onboarding.
2. PostgreSQL database using schema.sql; enforce ownership, listing availability, ledger and payout rules server-side.
3. Private object storage for ZIP archives. Never expose permanent public download URLs.
4. Payment provider integration with signed webhook verification and idempotency. FaucetPay Merchant access is not assumed to include marketplace escrow, split payments or seller payouts; verify account permissions and API terms before enabling.
5. Admin moderation queue, takedown/appeal process and audit trail.
6. Scheduled job to expire download entitlements after 7 days. Keep purchase and ownership records.
7. Payout service with address validation, minimum threshold, compliance checks, manual approval initially, and transaction hash recorded after payment.
8. Security controls: rate limits, malware scanning, ZIP path traversal checks, file-size limits, CSRF protection, authorization on every object, webhook signature verification, secret management and backups.

## Suggested initial operating policy
- Seller attests that they created the submitted work or have documented rights to distribute it.
- A purchased item is resellable only if its licence says transferable_resale.
- An exclusive sale transfers the licence slot. The previous owner loses the right to use, distribute or resell the model except for explicitly stated limited rights.
- Duplicate fingerprints trigger review, not automatic guilt. Similarity signals are advisory.
- Reports pause a listing only where credible evidence or a clear policy violation exists; provide notice and appeal.
- Suggested initial payout threshold: USD 5 equivalent, subject to provider minimums, fees, supported countries and applicable law. The proposed 10% commission is not a live promise.

## Not activated yet
The current site is static GitHub Pages. It has no authenticated marketplace backend, secure private file delivery, seller wallet ledger, payment webhook processing or payout engine. Do not advertise that buyers can pay, sellers can withdraw, or exclusive ownership is enforced until those systems are deployed and tested. Do not collect wallet addresses or payment credentials on the static site.

## Implementation order
1. Select backend/database, private storage and payment/payout provider.
2. Deploy schema and authenticated API.
3. Implement creator submission and admin moderation.
4. Implement checkout confirmation, atomic exclusive sale and ledger posting.
5. Implement private seven-day download entitlements.
6. Implement resale listing and atomic ownership transfer.
7. Implement payout requests and manually approved payouts.
8. Run security, concurrency, refund and end-to-end tests before enabling public sales.
