module CoralEsim
  module Products
    class Product
      DATA_TYPE = 'DATA_IN_TOTAL'.freeze
      DURATION_UNIT = 'DAY'.freeze
      SMS_SUPPORTED = 'SUPPORTED'.freeze

      attr_reader :raw, :data_gb, :days

      def initialize(raw)
        @raw = raw
        @data_gb = raw[:data_gb].to_d if raw[:data_type] == DATA_TYPE
        @days = raw[:duration].to_i if raw[:duration_unit] == DURATION_UNIT
      end

      def id
        raw.fetch(:id)
      end

      def name
        raw.fetch(:name)
      end

      def wholesale_price(currency:)
        price = raw[:prices]&.find { |entry| entry[:currency_code] == currency }
        price&.dig(:wholesale_price)&.to_d
      end

      def network_speed
        raw[:network_speed]
      end

      def sms_supported?
        SMS_SUPPORTED.casecmp?(raw[:sms_status].to_s)
      end

      def topup_enabled?
        !!raw[:is_topup_enabled]
      end
    end
  end
end
