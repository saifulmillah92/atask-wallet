class UserOutput < ApplicationOutput
  def format
    { id: object.id, email: object.email, name: object.name, role: object.role }
  end
end
