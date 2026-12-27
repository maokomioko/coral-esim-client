require 'spec_helper'

RSpec.describe CoralEsim do
  describe '.valid_signature?' do
    let(:body) { '{"notify_id":"abc"}' }
    let(:signature) { OpenSSL::HMAC.hexdigest('SHA256', 'webhook-test', body) }

    it 'accepts mixed-case hex and checks the original bytes' do
      expect(described_class.valid_signature?(body, signature.upcase)).to be(true)
      expect(described_class.valid_signature?("#{body} ", signature)).to be(false)
      expect(described_class.valid_signature?(body, nil)).to be(false)
    end

    context 'without a configured secret' do
      before { described_class.config.webhook_secret = nil }

      it 'rejects signed deliveries' do
        expect(described_class.valid_signature?(body, signature)).to be(false)
      end
    end
  end
end
