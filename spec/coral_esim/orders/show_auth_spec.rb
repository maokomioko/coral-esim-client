require 'spec_helper'

RSpec.describe CoralEsim::Orders::Show do
  let(:token_url) { 'https://partner.example.test/v1/oauth/token' }
  let(:order_url) { 'https://partner.example.test/v1/esim/orders/1' }
  let(:payload) { { client_id: 'test-id', client_secret: 'test-secret', grant_type: 'client_credentials' } }
  let(:token_request) { stub_request(:post, token_url).with(body: payload) }
  let(:order_request) do
    stub_request(:get, order_url).with(headers: { 'Authorization' => 'Bearer fresh' }).to_return_json(body: { order_id: '1' })
  end

  describe '#call!' do
    context 'with a transient timeout' do
      before do
        token_request.to_raise(Net::ReadTimeout).then.to_return_json(body: { access_token: 'fresh', expires_in: 3600 })
        order_request
      end

      it 'retries the mint once and reuses its bearer token across operations' do
        2.times { expect(described_class.new.call!(order_id: '1').value!).to eq(order_id: '1') }

        expect(token_request).to have_been_requested.twice
        expect(order_request).to have_been_requested.twice
      end
    end

    { base_url: 'https://other.example.test', client_id: 'new-id', client_secret: 'new-secret' }.each do |setting, value|
      context "when the #{setting} changes" do
        before do
          token_request.to_return_json(body: { access_token: 'fresh', expires_in: 3600 })
          order_request
          described_class.new.call!(order_id: '1')

          CoralEsim.config.public_send("#{setting}=", value)
          url = CoralEsim.config.base_url
          credentials = payload.merge(client_id: CoralEsim.config.client_id, client_secret: CoralEsim.config.client_secret)
          stub_request(:post, "#{url}/v1/oauth/token").with(body: credentials).to_return_json(body: { access_token: 'other', expires_in: 3600 })
          stub_request(:get, "#{url}/v1/esim/orders/1").with(headers: { 'Authorization' => 'Bearer other' }).to_return_json(body: { order_id: 'other' })
        end

        it 'uses only the new credentials to read the order' do
          expect(described_class.new.call!(order_id: '1').value!).to eq(order_id: 'other')
        end
      end
    end

    context 'when the token endpoint requests a longer wait' do
      before { token_request.to_return(status: 429, headers: { 'Retry-After' => '4' }) }

      it 'leaves the retry to the caller without sending the order request' do
        expect { described_class.new.call!(order_id: '1') }.to raise_error(CoralEsim::ApiError)
        expect(token_request).to have_been_requested.once
        expect(WebMock).not_to have_requested(:get, order_url)
      end
    end

    context 'when token timeouts persist' do
      before { token_request.to_raise(Net::ReadTimeout) }

      it 'does not multiply mint attempts by the GET retry policy' do
        expect { described_class.new.call!(order_id: '1') }.to raise_error(Faraday::TimeoutError, /Net::ReadTimeout/)
        expect(token_request).to have_been_requested.twice
        expect(WebMock).not_to have_requested(:get, order_url)
      end
    end

    context 'with two minutes or less remaining' do
      before do
        token_request.to_return_json(body: { access_token: 'fresh', expires_in: 120 })
        order_request
      end

      it 'uses the token for the current request only' do
        2.times { described_class.new.call!(order_id: '1') }

        expect(token_request).to have_been_requested.twice
      end
    end

    context 'when an authentication failure echoes a token' do
      before { token_request.to_return_json(status: 401, body: { access_token: 'sensitive', error: 'unauthorized' }) }

      it 'does not expose the token in the failure message' do
        expect { described_class.new.call!(order_id: '1') }.to raise_error(CoralEsim::ApiError, 'Invalid access token response')
      end
    end

    context 'with a malformed token response' do
      before { token_request.to_return_json(body: { access_token: ' ', expires_in: 3600 }) }

      it 'does not send an unauthenticated request' do
        expect { described_class.new.call!(order_id: '1') }.to raise_error(CoralEsim::ApiError, 'Invalid access token response')
        expect(WebMock).not_to have_requested(:get, order_url)
      end
    end
  end
end
