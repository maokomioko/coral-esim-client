module CoralEsim
  module Orders
    class Create < Operation
      QUANTITY_RANGE = (1..10)

      private

      def request(product_id:, quantity:, total_price:)
        require_value!(product_id, 'Product ID is required.')
        raise ArgumentError, 'Quantity must be between 1 and 10.' unless quantity.is_a?(Integer) && QUANTITY_RANGE.cover?(quantity)

        price = total_price.to_f
        raise ArgumentError, 'Total price must be a positive number.' unless price.positive? && price.finite?

        payload = { product_id:, quantity:, currency: 'USD', total_price: price }
        Client.request(:post, 'v1/esim/orders', payload)
      end
    end
  end
end
