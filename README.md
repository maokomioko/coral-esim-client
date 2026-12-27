# Coral eSIM Client

A Ruby client for the [Coral eSIM](https://coral-esim.com/en) partner API. Search plans by country, order eSIMs, check provisioning, cancel a specific eSIM, and verify webhook signatures. No Rails dependency.

## Install and configure

Requires Ruby 4.0 or later and Coral partner credentials. Add the [gem](https://rubygems.org/gems/coral-esim-client) to your application:

```sh
bundle add coral-esim-client
```

Configure the client once at startup. Set `CORAL_ESIM_BASE_URL` to the HTTPS partner API base URL for your environment, without `/v1`. Use matching credentials. The webhook secret is only needed for incoming events.

```ruby
require 'coral-esim-client'

CoralEsim.configure do |config|
  config.base_url = ENV.fetch('CORAL_ESIM_BASE_URL')
  config.client_id = ENV.fetch('CORAL_ESIM_CLIENT_ID')
  config.client_secret = ENV.fetch('CORAL_ESIM_CLIENT_SECRET')
  config.webhook_secret = ENV['CORAL_ESIM_WEBHOOK_SECRET']
end
```

The default [token store](lib/coral_esim/memory_token_store.rb) fetches an OAuth token on demand and caches it in memory per process. A token with two minutes or less to live is used only for the current request. Changing the base URL, client ID or secret requires a new token.

## Use cases

### Show plans available in Sweden

Search returns one array of products, fetching 50 at a time until a short page or the reported total. Each product exposes the original `raw` data. `data_gb` is set only for total-data plans and `days` only for durations measured in days. `wholesale_price` returns a `BigDecimal`, or `nil` if the requested currency is missing.

```ruby
plans = CoralEsim::Products::Search.new.call!(country_code: 'SE').value!

plans.each do |plan|
  usd = plan.wholesale_price(currency: 'USD')
  next unless usd

  puts [plan.id, plan.name, plan.data_gb, plan.days, usd.to_s('F')].join(' | ')
end
```

### Buy a selected plan

**Check `CORAL_ESIM_BASE_URL` first. This places a real order if it points to production.** Use the `plans` from the search above and set `CORAL_PRODUCT_ID` to the ID the buyer selected. Confirm the price before submitting. Quantity must be an integer from 1 to 10. Send the **total** in USD, not the unit price.

```ruby
product_id = ENV.fetch('CORAL_PRODUCT_ID')
plan = plans.find { |item| item.id == product_id } or raise 'Plan unavailable'
unit_price = plan.wholesale_price(currency: 'USD') or raise 'No USD price'
quantity = 2

order = CoralEsim::Orders::Create.new.call!(
  product_id: plan.id,
  quantity: quantity,
  total_price: unit_price * quantity
).value!
order_id = order.fetch(:order_id)
```

Save `order_id` with the purchase. If the request times out, Coral may already have accepted it. Reconcile the purchase before submitting again.

### Check whether the eSIMs are ready

Use the saved `order_id`. If the list is empty, check again later with a bounded polling schedule rather than placing another order. Treat the returned eSIM details as sensitive.

```ruby
order = CoralEsim::Orders::Show.new.call!(order_id: order_id).value!
esims = order.fetch(:esims)
puts esims.empty? ? 'Provisioning' : "#{esims.size} eSIM(s) ready"
```

### Cancel one eSIM from an order

**This requests cancellation.** Use the ICCID of the specific eSIM the buyer chose, not just the order ID. Check Coral's response for the outcome and any refund.

```ruby
iccid = ENV.fetch('CORAL_ESIM_ICCID')
raise 'ICCID not in this order' unless esims.any? { |esim| esim[:iccid] == iccid }

cancellation = CoralEsim::Orders::Cancel.new.call!(order_id: order_id, iccid: iccid).value!
puts cancellation[:status]
refund = cancellation[:refund]
puts [refund[:refunded_amount], refund[:currency]].join(' ') if refund
```

### Verify a webhook before processing it

Pass the original request body and the `X-Signature` header. Parsing and re-encoding JSON first can change the signed bytes. The verifier returns `false` if the secret or signature is missing.

```ruby
def verified_event(raw_body, signature)
  return unless CoralEsim.valid_signature?(raw_body, signature)

  JSON.parse(raw_body, symbolize_names: true)
end
```

Reject an invalid signature or malformed JSON. Deduplicate verified events by `:notify_id` in your application before applying side effects.

## Handle failures

`call` wraps `CoralEsim::Error` and `Faraday::Error` in a `Failure`. Other exceptions propagate. `call!` raises on failure and returns a `Success` on success, so use `.value!` to unwrap it. Order responses are hashes with symbol keys.

```ruby
result = CoralEsim::Orders::Show.new.call(order_id: order_id)
if result.success?
  order = result.value!
else
  error = result.failure
  case error
  when CoralEsim::ApiError      then warn "Coral returned HTTP #{error.status}"
  when CoralEsim::ArgumentError then warn error.message
  when Faraday::Error           then warn 'Transport failure'
  end
end
```

| Request | Automatic retries after the first attempt |
|---|---|
| OAuth token | Up to 1 |
| Order lookup | Up to 3 |
| Product search, order creation or cancellation | None |

Retries cover transient transport failures and HTTP 429, 502, 503 and 504. The token and order requests have separate retry budgets. Avoid logging raw responses, credentials or activation details.

## Run the tests

```sh
bundle install
bundle exec rspec spec
```

The specs use WebMock and do not require a Coral account.
