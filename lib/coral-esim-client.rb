require 'bigdecimal/util'
require 'dry/monads'
require 'faraday'
require 'faraday/retry'
require 'json'
require 'openssl'
require 'uri'

require_relative 'coral_esim/version'
require_relative 'coral_esim/error'
require_relative 'coral_esim/memory_token_store'
require_relative 'coral_esim/config'
require_relative 'coral_esim/client'
require_relative 'coral_esim/operation'
require_relative 'coral_esim/orders/create'
require_relative 'coral_esim/orders/show'
require_relative 'coral_esim/orders/cancel'
require_relative 'coral_esim/products/search'
require_relative 'coral_esim/products/product'

module CoralEsim
  def self.configure(&)
    @config = Config.new.tap(&)
  end

  def self.config
    @config ||= Config.new
  end

  def self.valid_signature?(body, signature)
    secret = config.webhook_secret
    return false if secret.to_s.empty?
    return false unless signature&.bytesize == 64

    expected = OpenSSL::HMAC.hexdigest('SHA256', secret, body)
    OpenSSL.fixed_length_secure_compare(signature.b.downcase, expected)
  end
end
