# Turns a record into the JSON the API returns, so controllers only pick
# which output to render:
#
#   render json: UserOutput.new(user)
#
# Subclasses implement #format. Rails calls #as_json when rendering.
class ApplicationOutput
  def initialize(object)
    @object = object
  end

  def as_json(*)
    format
  end

  private
    attr_reader :object

    # Amounts are strings with two decimals, so clients never round them
    # through a float.
    def money(amount)
      amount.to_d.to_fs(:rounded, precision: 2)
    end
end
