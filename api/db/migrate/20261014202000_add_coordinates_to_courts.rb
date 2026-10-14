# Where a court is, so "who's free near me" can measure from the player to the
# court — the place they would actually go. Nobody's own location is stored:
# the player's comes with the request and goes with it. Filled by the operator
# in Avo (pasted from 2GIS); a court without them is simply not measured.
class AddCoordinatesToCourts < ActiveRecord::Migration[8.1]
  def change
    add_column :courts, :latitude, :decimal, precision: 9, scale: 6
    add_column :courts, :longitude, :decimal, precision: 9, scale: 6
  end
end
