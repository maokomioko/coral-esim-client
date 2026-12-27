require 'spec_helper'

RSpec.describe CoralEsim::Orders do
  include_context 'with a valid token'

  let(:orders) { 'https://partner.example.test/v1/esim/orders' }
  let(:args) { { product_id: 'PLAN', quantity: 2, total_price: BigDecimal('1.60') } }

  describe CoralEsim::Orders::Create do
    subject(:result) { described_class.new.call(**args) }

    context 'with a valid order' do
      let(:order) { { order_id: 'ABC', product_id: 'PLAN', help_links: [{ url: 'https://example.test/setup' }] } }

      before do
        stub_request(:post, orders).with(body: { product_id: 'PLAN', quantity: 2, currency: 'USD', total_price: 1.6 })
          .to_return_json(status: 201, body: order)
      end

      it 'returns the order and nested setup information' do
        expect(result.value!).to eq(order)
      end
    end

    context 'when the response is lost' do
      before { stub_request(:post, orders).to_raise(Net::ReadTimeout) }

      it 'never resubmits the order' do
        expect(result.failure).to be_a(Faraday::TimeoutError)
        expect(WebMock).to have_requested(:post, orders).once
      end
    end

    context 'when the server responds with a retryable status' do
      before { stub_request(:post, orders).to_return_json(status: 503, body: { error: { message: 'Unavailable' } }) }

      it 'preserves the API rejection without resubmitting the order' do
        expect(result.failure).to be_a(CoralEsim::ApiError).and have_attributes(status: 503, message: 'Unavailable')
        expect(WebMock).to have_requested(:post, orders).once
      end
    end

    {
      product_id: ['  ', 'Product ID is required.'],
      quantity: [0, 'Quantity must be between 1 and 10.'],
      total_price: [-1, 'Total price must be a positive number.']
    }.each do |field, (value, message)|
      context "with an invalid #{field}" do
        let(:args) { super().merge(field => value) }

        it 'rejects the request before dispatch' do
          expect(result.failure).to be_a(CoralEsim::ArgumentError).and have_attributes(message:)
          expect(WebMock).not_to have_requested(:post, orders)
        end
      end
    end
  end

  describe CoralEsim::Orders::Show do
    let(:order) { { order_id: 'ABC', esims: [{ iccid: '123' }] } }
    let(:request) { stub_request(:get, "#{orders}/ABC") }

    before { request.to_return(status: 502).then.to_return_json(body: order) }

    it 'retries a transient read error and returns symbolized eSIM data' do
      expect(described_class.new.call!(order_id: 'ABC').value!).to eq(order)
      expect(request).to have_been_requested.twice
    end

    it 'rejects a missing order identifier' do
      expect { described_class.new.call!(order_id: '') }.to raise_error(CoralEsim::ArgumentError, 'Order ID is required.')
    end
  end

  describe CoralEsim::Orders::Cancel do
    let(:refund) { { status: 'refunded', refund: { refunded_amount: 1.6, currency: 'USD' } } }

    before { stub_request(:post, "#{orders}/ABC/cancel").with(body: { iccid: '123' }).to_return_json(body: refund) }

    it 'cancels the specified eSIM and returns the refund' do
      expect(described_class.new.call!(order_id: 'ABC', iccid: '123').value!).to eq(refund)
    end

    it 'rejects a missing ICCID' do
      expect { described_class.new.call!(order_id: 'ABC', iccid: '') }.to raise_error(CoralEsim::ArgumentError, 'ICCID is required.')
    end
  end
end
