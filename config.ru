require './application.rb'
require 'sinatra'

set :environment, :production
disable :run, :reload

use Rack::Session::Cookie, key: 'rack.session',
   path: '/',
   secret: Settings.orcid.key * 4,
   domain: Settings.cookie_domain,
   expire_after: 2592000,
   httponly: true,
   same_site: :lax

if defined?(PhusionPassenger)
   PhusionPassenger.require_passenger_lib 'rack/out_of_band_gc'

   # Trigger out-of-band GC every 5 requests.
   use PhusionPassenger::Rack::OutOfBandGc, 5
end

map '/admin/sidekiq' do
   run ->(env) {
      ActiveRecord::Base.connection_pool.with_connection do
         session = env['rack.session']
         user_id = session.dig(:omniauth, :id)
         user = User.find_by(id: user_id) if user_id
         unless user&.is_admin?
            return [302, { 'location' => '/admin' }, []]
         end
         Sidekiq::Web.call(env)
      end
   }
end

map '/' do
   run BIONOMIA
end