require 'spec_helper'

RSpec.describe CoralEsim::Products::Search do
  include_context 'with a valid token'

  let(:url) { 'https://partner.example.test/v1/esim/products/search' }
  let(:product) do
    {
      id: 'PLAN', name: 'Example', data_type: 'DATA_IN_TOTAL', duration_unit: 'DAY', data_gb: '5.5', duration: '15',
      sms_status: 'supported', is_topup_enabled: true, network_speed: '5G',
      prices: [{ currency_code: 'EUR', wholesale_price: '5.00' }, { currency_code: 'USD', wholesale_price: '6.75' }]
    }
  end

  describe '#call!' do
    let(:second_page) { Array.new(50, product.merge(id: 'SECOND', duration_unit: 'MONTH', data_type: 'DAILY')) }

    before do
      stub_request(:post, url).with(body: { page: 1, page_size: 50, country: 'SE' })
        .to_return_json(body: { total: 100, products: Array.new(50, product) })
      stub_request(:post, url).with(body: { page: 2, page_size: 50, country: 'SE' })
        .to_return_json(body: { products: second_page })
    end

    it 'reads every page and preserves the original product alongside normalized units and wholesale prices' do
      products = described_class.new.call!(country_code: 'SE').value!

      expect(products.size).to eq(100)
      expect(products.first).to have_attributes(
        raw: product, id: 'PLAN', data_gb: BigDecimal('5.5'), days: 15, sms_supported?: true, topup_enabled?: true, network_speed: '5G'
      )
      expect(products.first.wholesale_price(currency: 'USD')).to eq(BigDecimal('6.75'))
      expect(products.last).to have_attributes(id: 'SECOND', data_gb: nil, days: nil)
    end

    context 'when the catalog shrinks between pages' do
      let(:second_page) { [product.merge(id: 'LAST')] }

      it 'stops at the short page even before reaching the original total' do
        products = described_class.new.call!(country_code: 'SE').value!

        expect(products.size).to eq(51)
        expect(products.last.id).to eq('LAST')
      end
    end
  end
end
