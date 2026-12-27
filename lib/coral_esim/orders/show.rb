module CoralEsim
  module Orders
    class Show < Operation
      private

      def request(order_id:)
        require_value!(order_id, 'Order ID is required.')
        Client.request(:get, "v1/esim/orders/#{URI.encode_uri_component(order_id)}")
      end
    end
  end
end
