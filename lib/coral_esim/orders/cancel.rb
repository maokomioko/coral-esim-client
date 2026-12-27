module CoralEsim
  module Orders
    class Cancel < Operation
      private

      def request(order_id:, iccid:)
        require_value!(order_id, 'Order ID is required.')
        require_value!(iccid, 'ICCID is required.')

        Client.request(:post, "v1/esim/orders/#{URI.encode_uri_component(order_id)}/cancel", { iccid: })
      end
    end
  end
end
