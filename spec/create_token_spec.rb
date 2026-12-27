# frozen_string_literal: true

require 'jwt'
require 'stream-chat'

describe 'StreamChat::Client#create_token' do
  let(:client) { StreamChat::Client.new('key', 'secret') }

  it 'signs a token for the user' do
    payload = JWT.decode(client.create_token('jane'), 'secret', true, { algorithm: 'HS256' })
    expect(payload[0]).to eq('user_id' => 'jane')
  end

  it 'refuses an empty user id' do
    expect { client.create_token('') }.to raise_error(ArgumentError, 'user_id is required')
  end

  it 'refuses a nil user id' do
    expect { client.create_token(nil) }.to raise_error(StandardError)
  end
end
