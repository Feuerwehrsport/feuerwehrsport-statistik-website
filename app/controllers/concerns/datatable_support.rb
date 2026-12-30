# frozen_string_literal: true

module DatatableSupport
  extend ActiveSupport::Concern

  # biggest page size offered by DataTables
  MAX_LENGTH = 100

  included do
    class_attribute :datatables
    self.datatables = {}.with_indifferent_access
    helper_method :datatables
  end

  class_methods do
    def datatable(action_name, key, klass, options = {}, &)
      datatables[action_name] ||= {}
      datatables[action_name][key] = structure = Datatables::Structure.build(self, klass:, &).decorate

      before_action(only: action_name) do
        next unless request.format.json? && params[:datatable].to_s == key.to_s
        next head(:bad_request) unless valid_datatable_params?

        collection = options[:collection] || klass.order(:id)
        collection = collection.call if collection.respond_to?(:call)
        count = collection.count

        collection = structure.search(collection, datatable_search)
        filter_count = collection.count

        assign_datatable_order(structure)
        collection = structure.order_collection(collection, resource_class: klass)
        page = (datatable_integer(:start) / datatable_length) + 1
        collection = collection.paginate(page:, per_page: datatable_length)
        render json: {
          draw: params[:draw].to_s.to_i,
          recordsTotal: count,
          recordsFiltered: filter_count,
          data: collection.decorate.map { |r| structure.map { |field| field.value(r) } },
        }
      end
    end
  end

  private

  # DataTables always sends these parameters, only crawlers call the url without them
  # (order is optional: it is missing if the user has reset the sorting)
  def valid_datatable_params?
    datatable_search.is_a?(String) && datatable_search.exclude?("\0") &&
      datatable_integer(:start)&.>=(0) && datatable_integer(:length)&.positive?
  end

  def datatable_search
    params[:search][:value] if params[:search].is_a?(ActionController::Parameters)
  end

  def datatable_length
    [datatable_integer(:length), MAX_LENGTH].min
  end

  def datatable_integer(key)
    Integer(params[key].to_s, 10, exception: false)
  end

  # converts order from DataTables (column index and direction) to the format of the index structures
  def assign_datatable_order(structure)
    return unless params[:order].is_a?(ActionController::Parameters)

    order = params[:order]['0']
    return unless order.is_a?(ActionController::Parameters)

    field = structure.to_a[order[:column].to_s.to_i]
    params[:order] = "#{field.name}_#{order[:dir]}" if field
  end
end
