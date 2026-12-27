module CoralEsim
  module Products
    class Search < Operation
      PAGE_SIZE = 50

      private

      def request(country_code:)
        require_value!(country_code, 'Country code is required.')
        products = []
        total = nil
        page = 1

        loop do
          payload = { page:, page_size: PAGE_SIZE, country: country_code }
          body = Client.request(:post, 'v1/esim/products/search', payload)
          rows = body.fetch(:products, [])
          total ||= body.fetch(:total)
          rows.each { |row| products << Product.new(row) }
          break if rows.size < PAGE_SIZE || products.size >= total

          page += 1
        end

        products
      end
    end
  end
end
