# typed: false
# frozen_string_literal: true

require 'json'
require 'socket'
require 'stream-chat'

# Path encoding tests. Requests go through the client's own Faraday connection
# to a local HTTP server, so they assert on the request line as sent, and they
# need no Stream credentials.
describe 'request path encoding' do
  file = File.expand_path('data/helloworld.txt', __dir__)
  user = { id: 'jane' }

  # Every public method that puts a value in the path:
  # name => [HTTP method, path with one %s per encoded value, call].
  client_methods = {
    review_flag_report: ['PATCH', '/moderation/reports/%s', ->(c, id) { c.review_flag_report(id, 'reviewed', 'jane') }],
    get_message: ['GET', '/messages/%s', ->(c, id) { c.get_message(id) }],
    delete_user: ['DELETE', '/users/%s', ->(c, id) { c.delete_user(id) }],
    deactivate_user: ['POST', '/users/%s/deactivate', ->(c, id) { c.deactivate_user(id) }],
    reactivate_user: ['POST', '/users/%s/reactivate', ->(c, id) { c.reactivate_user(id) }],
    export_user: ['GET', '/users/%s/export', ->(c, id) { c.export_user(id) }],
    pin_message: ['PUT', '/messages/%s', ->(c, id) { c.pin_message(id, 'jane') }],
    unpin_message: ['PUT', '/messages/%s', ->(c, id) { c.unpin_message(id, 'jane') }],
    commit_message: ['POST', '/messages/%s/commit', ->(c, id) { c.commit_message(id) }],
    update_message: ['POST', '/messages/%s', ->(c, id) { c.update_message({ 'id' => id }) }],
    update_message_partial: ['PUT', '/messages/%s', ->(c, id) { c.update_message_partial(id, { set: { a: 1 } }) }],
    delete_message: ['DELETE', '/messages/%s', ->(c, id) { c.delete_message(id) }],
    hard_delete_message: ['DELETE', '/messages/%s', ->(c, id) { c.hard_delete_message(id) }],
    delete_message_for_me: ['DELETE', '/messages/%s', ->(c, id) { c.delete_message_for_me(id, 'jane') }],
    delete_message_with_options: ['DELETE', '/messages/%s', ->(c, id) { c.delete_message_with_options(id, hard: true) }],
    undelete_message: ['POST', '/messages/%s/undelete', ->(c, id) { c.undelete_message(id, 'jane') }],
    get_channel_type: ['GET', '/channeltypes/%s', ->(c, id) { c.get_channel_type(id) }],
    update_channel_type: ['PUT', '/channeltypes/%s', ->(c, id) { c.update_channel_type(id, replies: true) }],
    delete_channel_type: ['DELETE', '/channeltypes/%s', ->(c, id) { c.delete_channel_type(id) }],
    get_campaign: ['GET', '/campaigns/%s', ->(c, id) { c.get_campaign(id) }],
    update_campaign: ['PUT', '/campaigns/%s', ->(c, id) { c.update_campaign(id, {}) }],
    delete_campaign: ['DELETE', '/campaigns/%s', ->(c, id) { c.delete_campaign(id) }],
    start_campaign: ['POST', '/campaigns/%s/start', ->(c, id) { c.start_campaign(id) }],
    stop_campaign: ['POST', '/campaigns/%s/stop', ->(c, id) { c.stop_campaign(id) }],
    send_user_event: ['POST', '/users/%s/event', ->(c, id) { c.send_user_event(id, { event: { type: 'a' } }) }],
    translate_message: ['POST', '/messages/%s/translate', ->(c, id) { c.translate_message(id, 'fr') }],
    run_message_action: ['POST', '/messages/%s/action', ->(c, id) { c.run_message_action(id, {}) }],
    get_blocklist: ['GET', '/blocklists/%s', ->(c, id) { c.get_blocklist(id) }],
    update_blocklist: ['PUT', '/blocklists/%s', ->(c, id) { c.update_blocklist(id, ['word']) }],
    delete_blocklist: ['DELETE', '/blocklists/%s', ->(c, id) { c.delete_blocklist(id) }],
    get_export_channel_status: ['GET', '/export_channels/%s', ->(c, id) { c.get_export_channel_status(id) }],
    get_task: ['GET', '/tasks/%s', ->(c, id) { c.get_task(id) }],
    get_command: ['GET', '/commands/%s', ->(c, id) { c.get_command(id) }],
    update_command: ['PUT', '/commands/%s', ->(c, id) { c.update_command(id, {}) }],
    delete_command: ['DELETE', '/commands/%s', ->(c, id) { c.delete_command(id) }],
    get_permission: ['GET', '/permissions/%s', ->(c, id) { c.get_permission(id) }],
    update_permission: ['PUT', '/permissions/%s', ->(c, id) { c.update_permission(id, {}) }],
    delete_permission: ['DELETE', '/permissions/%s', ->(c, id) { c.delete_permission(id) }],
    delete_role: ['DELETE', '/roles/%s', ->(c, id) { c.delete_role(id) }],
    delete_push_provider: ['DELETE', '/push_providers/%s/%s', ->(c, type, name) { c.delete_push_provider(type, name) }],
    get_import: ['GET', '/imports/%s', ->(c, id) { c.get_import(id) }],
    create_reminder: ['POST', '/messages/%s/reminders', ->(c, id) { c.create_reminder(id, 'jane') }],
    update_reminder: ['PATCH', '/messages/%s/reminders', ->(c, id) { c.update_reminder(id, 'jane') }],
    delete_reminder: ['DELETE', '/messages/%s/reminders', ->(c, id) { c.delete_reminder(id, 'jane') }],
    update_scheduled_message: ['PATCH', '/scheduled_messages/%s', ->(c, id) { c.update_scheduled_message(id, message: {}) }],
    delete_scheduled_message: ['DELETE', '/scheduled_messages/%s', ->(c, id) { c.delete_scheduled_message(id) }],
    send_scheduled_message_now: ['POST', '/scheduled_messages/%s/send_now', ->(c, id) { c.send_scheduled_message_now(id) }]
  }

  # For paths under /channels the first two values are the type and id of the channel.
  channel_methods = {
    get_messages: ['GET', '/channels/%s/%s/messages', ->(ch) { ch.get_messages(['m1']) }],
    send_message: ['POST', '/channels/%s/%s/message', ->(ch) { ch.send_message({ text: 'hi' }, 'jane') }],
    schedule_message: ['POST', '/channels/%s/%s/message', ->(ch) { ch.schedule_message({ text: 'hi' }, 'jane', '2030-01-02T03:04:05Z') }],
    send_event: ['POST', '/channels/%s/%s/event', ->(ch) { ch.send_event({ type: 'typing.start' }, 'jane') }],
    send_reaction: ['POST', '/messages/%s/reaction', ->(ch, id) { ch.send_reaction(id, { type: 'love' }, 'jane') }],
    delete_reaction: ['DELETE', '/messages/%s/reaction/%s', ->(ch, id, type) { ch.delete_reaction(id, type, 'jane') }],
    create: ['POST', '/channels/%s/%s/query', ->(ch) { ch.create('jane') }],
    query: ['POST', '/channels/%s/%s/query', lambda(&:query)],
    refresh_state: ['POST', '/channels/%s/%s/query', lambda(&:refresh_state)],
    update: ['POST', '/channels/%s/%s', ->(ch) { ch.update({ color: 'blue' }) }],
    update_partial: ['PATCH', '/channels/%s/%s', ->(ch) { ch.update_partial({ color: 'blue' }) }],
    delete: ['DELETE', '/channels/%s/%s', lambda(&:delete)],
    truncate: ['POST', '/channels/%s/%s/truncate', lambda(&:truncate)],
    pin: ['PATCH', '/channels/%s/%s/member/%s', ->(ch, id) { ch.pin(id) }],
    unpin: ['PATCH', '/channels/%s/%s/member/%s', ->(ch, id) { ch.unpin(id) }],
    archive: ['PATCH', '/channels/%s/%s/member/%s', ->(ch, id) { ch.archive(id) }],
    unarchive: ['PATCH', '/channels/%s/%s/member/%s', ->(ch, id) { ch.unarchive(id) }],
    update_member_partial: ['PATCH', '/channels/%s/%s/member/%s', ->(ch, id) { ch.update_member_partial(id, set: { a: 1 }) }],
    add_members: ['POST', '/channels/%s/%s', ->(ch) { ch.add_members(['jane']) }],
    invite_members: ['POST', '/channels/%s/%s', ->(ch) { ch.invite_members(['jane']) }],
    accept_invite: ['POST', '/channels/%s/%s', ->(ch) { ch.accept_invite('jane') }],
    reject_invite: ['POST', '/channels/%s/%s', ->(ch) { ch.reject_invite('jane') }],
    add_moderators: ['POST', '/channels/%s/%s', ->(ch) { ch.add_moderators(['jane']) }],
    add_filter_tags: ['POST', '/channels/%s/%s', ->(ch) { ch.add_filter_tags(['vip']) }],
    remove_filter_tags: ['POST', '/channels/%s/%s', ->(ch) { ch.remove_filter_tags(['vip']) }],
    remove_members: ['POST', '/channels/%s/%s', ->(ch) { ch.remove_members(['jane']) }],
    assign_roles: ['POST', '/channels/%s/%s', ->(ch) { ch.assign_roles([{ user_id: 'jane', channel_role: 'channel_member' }]) }],
    demote_moderators: ['POST', '/channels/%s/%s', ->(ch) { ch.demote_moderators(['jane']) }],
    mark_read: ['POST', '/channels/%s/%s/read', ->(ch) { ch.mark_read('jane') }],
    get_replies: ['GET', '/messages/%s/replies', ->(ch, id) { ch.get_replies(id) }],
    get_reactions: ['GET', '/messages/%s/reactions', ->(ch, id) { ch.get_reactions(id) }],
    hide: ['POST', '/channels/%s/%s/hide', ->(ch) { ch.hide('jane') }],
    show: ['POST', '/channels/%s/%s/show', ->(ch) { ch.show('jane') }],
    send_file: ['POST', '/channels/%s/%s/file', ->(ch) { ch.send_file(file, user) }],
    send_image: ['POST', '/channels/%s/%s/image', ->(ch) { ch.send_image(file, user) }],
    delete_file: ['DELETE', '/channels/%s/%s/file', ->(ch) { ch.delete_file('https://example.com/a.txt') }],
    delete_image: ['DELETE', '/channels/%s/%s/image', ->(ch) { ch.delete_image('https://example.com/a.jpg') }],
    create_draft: ['POST', '/channels/%s/%s/draft', ->(ch) { ch.create_draft({ text: 'hi' }, 'jane') }],
    delete_draft: ['DELETE', '/channels/%s/%s/draft', ->(ch) { ch.delete_draft('jane') }],
    get_draft: ['GET', '/channels/%s/%s/draft', ->(ch) { ch.get_draft('jane') }]
  }

  moderation_methods = {
    get_config: ['GET', '/api/v2/moderation/config/%s', ->(m, key) { m.get_config(key) }],
    delete_config: ['DELETE', '/api/v2/moderation/config/%s', ->(m, key) { m.delete_config(key) }]
  }

  campaign_methods = {
    get: ['GET', '/campaigns/%s', lambda(&:get)],
    update: ['PUT', '/campaigns/%s', ->(ca) { ca.update({}) }],
    delete: ['DELETE', '/campaigns/%s', lambda(&:delete)],
    start: ['POST', '/campaigns/%s/start', lambda(&:start)],
    stop: ['POST', '/campaigns/%s/stop', lambda(&:stop)]
  }

  path_methods = {
    StreamChat::Client => client_methods,
    StreamChat::Channel => channel_methods,
    StreamChat::Moderation => moderation_methods,
    StreamChat::Campaign => campaign_methods
  }

  before(:all) do
    @server = TCPServer.new('127.0.0.1', 0)
    @requests = Queue.new
    @server_thread = Thread.new do
      loop { serve(@server.accept) }
    end
    @client = StreamChat::Client.new('key', 'secret', base_url: "http://127.0.0.1:#{@server.addr[1]}")
  end

  before { @requests.clear }

  after(:all) do
    @server_thread.kill
    @server.close
  end

  # Records the request line and the body, and answers with an empty object.
  def serve(socket)
    request_line = socket.gets
    return unless request_line

    length = 0
    while (header = socket.gets) && header != "\r\n"
      length = header.split(':', 2).last.to_i if header.downcase.start_with?('content-length:')
    end
    body = socket.read(length)
    http_method, target = request_line.split
    path, query = target.split('?', 2)
    @requests << { method: http_method, path: path, query: query, body: body }
    payload = '{"channel":{"id":"generated"}}'
    socket.write("HTTP/1.1 200 OK\r\nContent-Type: application/json\r\nContent-Length: #{payload.bytesize}\r\nConnection: close\r\n\r\n#{payload}")
  ensure
    socket.close
  end

  def sent_request
    expect(@requests.size).to eq(1)
    @requests.pop
  end

  # Runs a table entry with the given path values, in path order.
  def call_with(klass, template, call, values)
    values = values.dup
    target =
      if klass == StreamChat::Client then @client
      elsif klass == StreamChat::Moderation then @client.moderation
      elsif klass == StreamChat::Campaign then @client.campaign(campaign_id: values.shift)
      elsif template.start_with?('/channels/') then @client.channel(values.shift, channel_id: values.shift)
      else @client.channel('messaging', channel_id: 'general')
      end
    call.call(target, *values)
  end

  describe 'StreamChat.path_segment' do
    {
      '../users/other' => '..%2Fusers%2Fother',
      'x?hard_delete=true#' => 'x%3Fhard_delete%3Dtrue%23',
      'a/b' => 'a%2Fb',
      'a%2Fb' => 'a%252Fb',
      'a b' => 'a%20b',
      'a+b' => 'a%2Bb',
      'a\\b' => 'a%5Cb',
      'a:b' => 'a%3Ab',
      'http://a' => 'http%3A%2F%2Fa',
      '...' => '...',
      '%2e%2e' => '%252e%252e',
      "a\r\nb" => 'a%0D%0Ab',
      'é' => '%C3%A9',
      '!members-abc' => '%21members-abc',
      'Jane_doe-42' => 'Jane_doe-42',
      42 => '42',
      general: 'general'
    }.each do |value, encoded|
      it "encodes #{value.inspect} as #{encoded}" do
        expect(StreamChat.path_segment(value)).to eq(encoded)

        @client.get_message(value.to_s)
        expect(sent_request[:path]).to eq("/messages/#{encoded}")
      end
    end

    [nil, '', '.', '..'].each do |value|
      it "rejects #{value.inspect}" do
        expect { StreamChat.path_segment(value) }.to raise_error(ArgumentError, /path segment must not be/)
      end
    end
  end

  path_methods.each do |klass, methods|
    describe klass.name do
      methods.each do |name, (http_method, template, call)|
        count = template.scan('%s').size

        it "#{name} keeps every value inside its path segment" do
          values = Array.new(count) { |i| "../a b/#{i}?x=1#y%2Fz" }
          encoded = Array.new(count) { |i| "..%2Fa%20b%2F#{i}%3Fx%3D1%23y%252Fz" }

          call_with(klass, template, call, values)

          request = sent_request
          expect(request[:method]).to eq(http_method)
          expect(request[:path]).to eq(format(template, *encoded))
          expect(URI.decode_www_form(request[:query]).to_h).to include('api_key' => 'key')
        end

        it "#{name} leaves ordinary ids as they are" do
          values = Array.new(count) { |i| "Ordinary_id-#{i}" }

          call_with(klass, template, call, values)

          expect(sent_request[:path]).to eq(format(template, *values))
        end

        it "#{name} rejects dot segments without sending a request" do
          count.times do |position|
            ['.', '..'].each do |dots|
              values = Array.new(count, 'ordinary')
              values[position] = dots

              expect { call_with(klass, template, call, values) }.to raise_error(ArgumentError)
            end
          end
          expect(@requests).to be_empty
        end
      end
    end
  end

  # Calls every public method with a recognisable value for every argument, and
  # checks that the ones that put it in the path are all in the tables above.
  describe 'coverage of the tables' do
    marker = 'marker'
    # Take a relative URL as is, send no request, or (revoke_tokens) only call update_app_settings.
    skipped = {
      StreamChat::Client => %i[get post put patch delete send_file set_http_client verify_webhook verify_and_parse_webhook parse_sqs parse_sns revoke_tokens]
    }

    # The first candidate the sorbet type of the argument accepts.
    define_method(:argument_for) do |type|
      [{ 'id' => marker, username: marker }, marker, [{ 'id' => marker }], DateTime.now, 1, true].find { |value| type.valid?(value) }
    end

    path_methods.each do |klass, methods|
      it "lists every #{klass.name} method that puts a value in the path" do
        found = (klass.public_instance_methods(false) - skipped.fetch(klass, [])).select do |name|
          target = {
            StreamChat::Client => @client,
            StreamChat::Channel => @client.channel(marker, channel_id: marker),
            StreamChat::Moderation => @client.moderation,
            StreamChat::Campaign => @client.campaign(campaign_id: marker)
          }.fetch(klass)
          signature = T::Utils.signature_for_instance_method(klass, name)
          args = signature.arg_types.map { |_, type| argument_for(type) }
          args[0] = file if %i[send_file send_image].include?(name)
          kwargs = signature.kwarg_types.transform_values { |type| argument_for(type) }

          @requests.clear
          target.public_send(name, *args, **kwargs)
          !@requests.empty? && @requests.pop[:path].include?(marker)
        end

        expect(found).to match_array(methods.keys)
      end
    end
  end

  describe 'missing values' do
    it 'rejects an empty id without sending a request' do
      expect { @client.get_message('') }.to raise_error(ArgumentError)
      expect { @client.delete_user('') }.to raise_error(ArgumentError)
      expect { @client.update_message({ 'id' => '' }) }.to raise_error(ArgumentError)
      expect { @client.channel('messaging', channel_id: '').delete }.to raise_error(ArgumentError)
      expect { @client.channel('', channel_id: 'general').delete }.to raise_error(ArgumentError)
      expect { @client.channel('messaging', channel_id: 'general').pin('') }.to raise_error(StreamChat::StreamChannelException)
      expect(@requests).to be_empty
    end

    it 'rejects a nil id without sending a request' do
      # The sorbet signature rejects nil before the path is built.
      expect { @client.get_message(nil) }.to raise_error(TypeError)
      expect { @client.update_message({ 'id' => nil }) }.to raise_error(ArgumentError)
      expect(@requests).to be_empty
    end

    it 'keeps the error of a channel without an id' do
      channel = @client.channel('messaging')

      expect { channel.url }.to raise_error(StreamChat::StreamChannelException, 'channel does not have an id')
      expect { channel.refresh_state }.to raise_error(StreamChat::StreamChannelException, 'channel does not have an id')
      expect(@requests).to be_empty
    end
  end

  describe 'channels' do
    it 'creates a channel with an empty id like one without an id' do
      channel = @client.channel('messaging', channel_id: '', data: { 'members' => %w[jane john] })
      channel.create('jane')

      expect(sent_request[:path]).to eq('/channels/messaging/query')
      expect(channel.id).to eq('generated')
    end

    it 'queries a channel without an id' do
      channel = @client.channel('a/b')
      channel.query

      expect(sent_request[:path]).to eq('/channels/a%2Fb/query')
      expect(channel.id).to eq('generated')
    end

    it 'encodes the url once and leaves the cid as it is' do
      channel = @client.channel('messaging', channel_id: '!members-a/b')

      expect(channel.url).to eq('channels/messaging/%21members-a%2Fb')
      expect(channel.cid).to eq('messaging:!members-a/b')
    end

    it 'uploads a file to an encoded channel url' do
      @client.channel('messaging', channel_id: 'a/b:c%2Fd').send_file(file, user, 'text/plain')

      request = sent_request
      expect(request[:path]).to eq('/channels/messaging/a%2Fb%3Ac%252Fd/file')
      expect(request[:body]).to include(File.read(file))
    end
  end

  it 'accepts integer and symbol message ids' do
    @client.update_message({ 'id' => 42 })
    expect(sent_request[:path]).to eq('/messages/42')

    @client.update_message({ 'id' => :general })
    expect(sent_request[:path]).to eq('/messages/general')
  end
end
