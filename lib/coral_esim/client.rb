module CoralEsim
  module Client
    RETRY_OPTIONS = {
      max: 3,
      interval: 0.5,
      max_interval: 3,
      interval_randomness: 0.5,
      backoff_factor: 2,
      retry_statuses: [429, 502, 503, 504],
      exceptions: [*Faraday::Retry::Middleware::DEFAULT_EXCEPTIONS, Faraday::ConnectionFailed],
      methods: %i[get]
    }.freeze
    TOKEN_RETRY_OPTIONS = RETRY_OPTIONS.merge(max: 1, methods: %i[post]).freeze
    REFRESH_BUFFER = 120

    def self.request(method, path, payload = nil)
      config = ::CoralEsim.config
      url = config.base_url
      client_id = config.client_id
      client_secret = config.client_secret
      scope = OpenSSL::Digest::SHA256.hexdigest(JSON.generate([url, client_id, client_secret]))
      token = config.token_store.fetch(scope) { mint_token(url, client_id, client_secret) }
      http = connection(url, timeout: 15, retry_options: RETRY_OPTIONS)

      response = http.run_request(method, path, payload, { 'Authorization' => "Bearer #{token}" })
      raise ApiError, response unless response.success?

      response.body
    end

    def self.mint_token(url, client_id, client_secret)
      raise ArgumentError, 'Client ID and secret are required.' if client_id.to_s.empty? || client_secret.to_s.empty?

      http = connection(url, timeout: 20, retry_options: TOKEN_RETRY_OPTIONS)
      payload = { client_id:, client_secret:, grant_type: 'client_credentials' }

      token_with_ttl(http.post('v1/oauth/token', payload))
    end

    def self.token_with_ttl(response)
      body = response.body
      token = body[:access_token] if response.success? && body.is_a?(Hash)
      raise ApiError.new(response, 'Invalid access token response') unless token.is_a?(String) && !token.strip.empty?

      [token, body[:expires_in].to_i - REFRESH_BUFFER]
    end

    def self.connection(url, timeout:, retry_options:)
      raise ArgumentError, 'Base URL is required.' if url.to_s.empty?

      Faraday.new(url:) do |builder|
        builder.request :retry, retry_options
        builder.request :json
        builder.response :json, parser_options: { symbolize_names: true }
        builder.options.open_timeout = 5
        builder.options.timeout = timeout
      end
    end
    private_class_method :connection, :mint_token, :token_with_ttl
  end
end
