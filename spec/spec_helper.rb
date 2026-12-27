require 'coral-esim-client'
require 'webmock/rspec'

WebMock.disable_net_connect!

RSpec.configure do |config|
  config.order = :random
  config.before do
    CoralEsim.configure do |settings|
      settings.base_url = 'https://partner.example.test'
      settings.client_id = 'test-id'
      settings.client_secret = 'test-secret'
      settings.webhook_secret = 'webhook-test'
    end
  end
end

RSpec.shared_context 'with a valid token' do
  before do
    stub_request(:post, 'https://partner.example.test/v1/oauth/token').to_return_json(body: { access_token: 'token', expires_in: 3600 })
  end
end
