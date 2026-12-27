module CoralEsim
  class Operation
    include Dry::Monads[:result]

    def call(...)
      Success(request(...))
    rescue Error, Faraday::Error => e
      Failure(e)
    end

    def call!(...)
      result = call(...)
      raise result.failure if result.failure?

      result
    end

    private

    def require_value!(value, message)
      raise ArgumentError, message if value.nil? || value.match?(/\A[[:space:]]*\z/)
    end
  end
end
