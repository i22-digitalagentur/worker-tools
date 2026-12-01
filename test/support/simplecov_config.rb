SimpleCov.profiles.define 'lib' do
  skip '/test/'
  group 'Libraries', 'lib'
end

SimpleCov.start 'lib'
