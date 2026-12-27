module CoralEsim
  class Error < StandardError; end

  class ArgumentError < Error; end

  class ApiError < Error
    attr_reader :response, :raw_body, :status

    def initialize(response, message = nil)
      @response = response
      @raw_body = response.body
      @status = response.status

      super(message || error_message)
    end

    private

    def error_message
      error = raw_body[:error] if raw_body.is_a?(Hash)
      return error[:message] if error.is_a?(Hash) && error[:message]

      body = raw_body.to_s
      body.strip.empty? ? status.to_s : body
    end
  end
end
