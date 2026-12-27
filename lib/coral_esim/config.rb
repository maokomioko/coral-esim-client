module CoralEsim
  class Config
    attr_accessor :base_url, :client_id, :client_secret, :webhook_secret, :token_store

    def initialize
      @token_store = MemoryTokenStore.new
    end
  end
end
