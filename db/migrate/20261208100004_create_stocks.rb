class CreateStocks < ActiveRecord::Migration[8.1]
  def change
    create_table :stocks do |t|
      t.string :symbol, null: false
      t.string :name, null: false

      t.timestamps
    end

    add_index :stocks, :symbol, unique: true
    add_check_constraint :stocks, "symbol = upper(symbol)", name: "stocks_symbol_upper_case"
  end
end
