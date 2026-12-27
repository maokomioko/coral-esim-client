module CoralEsim
  class MemoryTokenStore
    def initialize
      @lock = Mutex.new
    end

    def fetch(scope)
      @lock.synchronize do
        return @token if @scope == scope && Process.clock_gettime(Process::CLOCK_MONOTONIC) < @expires_at

        token, ttl = yield
        if ttl.positive?
          @scope = scope
          @token = token
          @expires_at = Process.clock_gettime(Process::CLOCK_MONOTONIC) + ttl
        end

        token
      end
    end
  end
end
