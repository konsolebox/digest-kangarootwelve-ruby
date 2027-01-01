require 'minitest/autorun'
require File.expand_path('../lib/digest/kangarootwelve', __dir__)

def get_repeated_0x00_to_0xfa(length)
  hex = (0..0xfa).to_a.map{ |e| format '%2x', e }.join
  str = [hex].pack('H*')
  cycles = (Float(length) / str.size).ceil
  [str].cycle(cycles).to_a.join[0...length]
end

def get_repeated_0xff(length)
  str = ['ffffffffffffffffffff'].pack('H*')
  cycles = (Float(length) / str.size).ceil
  [str].cycle(cycles).to_a.join[0...length]
end

def hex_encode(str)
  str.unpack('H*').pop
end

describe Digest::KangarooTwelve do
  it 'produces implementation classes' do
    _(Digest::KangarooTwelve[32].superclass).must_equal Digest::KangarooTwelve::Impl
    _(Digest::KangarooTwelve[32].digest_length).must_equal 32
    _(Digest::KangarooTwelve.implement(digest_length: 64).superclass).must_equal Digest::KangarooTwelve::Impl
    _(Digest::KangarooTwelve.implement(digest_length: 64).digest_length).must_equal 64
  end

  it 'produces a default implemention with a security level of 128 and digest length of 64' do
    _(Digest::KangarooTwelve.implement).must_equal Digest::KT128_512
    _(Digest::KangarooTwelve.default).must_equal Digest::KT128_512
    _(Digest::KT128_512.security_level).must_equal 128
    _(Digest::KT128_512.digest_length).must_equal 64
  end

  it 'produces instances that are consistent with produced implementation classes' do
    _(Digest::KangarooTwelve[32].new.class).must_equal Digest::KT128_256
    _(Digest::KangarooTwelve.implement(security_level: 256, digest_length: 48)).must_equal Digest::KT256_384
  end

  it 'produces instances with the same attributes as their classes' do
    Digest::KangarooTwelve.implement(n: 'SecretHash', s: 256, d: 64, c: 'secret')
    _(Digest::SecretHash.new.security_level).must_equal Digest::SecretHash.security_level
    _(Digest::SecretHash.new.block_length).must_equal Digest::SecretHash.block_length
    _(Digest::SecretHash.new.digest_length).must_equal Digest::SecretHash.digest_length
    _(Digest::SecretHash.new.customization).must_equal Digest::SecretHash.customization
  end

  it 'produces hashes' do
    _(Digest::KangarooTwelve.default.digest('').class).must_equal String
    _(Digest::KangarooTwelve.default.hexdigest('').class).must_equal String
    _(Digest::KangarooTwelve.default.new.digest('').class).must_equal String
    _(Digest::KangarooTwelve.default.new.hexdigest('').class).must_equal String
  end

  it 'produces similar output with its digest and hexdigest methods' do
    digest_a = Digest::KangarooTwelve[32].digest('abcd')
    _(digest_a.class).must_equal String
    digest_b = Digest::KangarooTwelve[32].new.digest('abcd')
    _(digest_b.class).must_equal String
    _(digest_a).must_equal digest_b
    hex_digest_a = Digest::KangarooTwelve[32].hexdigest('abcd')
    _(hex_digest_a.class).must_equal String
    hex_digest_b = Digest::KangarooTwelve[32].new.hexdigest('abcd')
    _(hex_digest_b.class).must_equal String
    _(hex_digest_a).must_equal hex_digest_b
    _(hex_digest_a).must_equal hex_encode(digest_a)
  end

  it 'works with customization strings' do
    Digest::KangarooTwelve.implement(customization: 'abcd').new.digest('')
  end

  it 'produces implementations with small and long option names' do
    a = Digest::KangarooTwelve.implement(n: 'KangarooTwelveTestA', d: 48, c: 'abcd')
    b = Digest::KangarooTwelve.implement(name: 'KangarooTwelveTestB', digest_length: 48, customization: 'abcd')
    c = Digest::KangarooTwelve.implement(name: 'KangarooTwelveTestC', digest_length: 48, customization_hex: '61626364')
    d = Digest::KangarooTwelve.implement(name: 'KangarooTwelveTestD', digest_length: 48, ch: '61626364')
    _(a.name).must_equal 'Digest::KangarooTwelveTestA'
    _(b.name).must_equal 'Digest::KangarooTwelveTestB'
    _(a.digest_length).must_equal 48
    _(b.digest_length).must_equal a.digest_length
    _(a.customization).must_equal 'abcd'
    _(b.customization).must_equal a.customization
    _(c.customization).must_equal a.customization
    _(d.customization).must_equal a.customization
  end

  it 'has a customization method that returns nil when customization string is undefined' do
    _(Digest::KangarooTwelve.implement.customization).must_be_nil
  end

  it 'has a customization_hex method that returns hex of customization string, or nil' do
    _(Digest::KangarooTwelve.implement(c: 'abcd').customization_hex).must_equal '61626364'
    _(Digest::KangarooTwelve.implement.customization_hex).must_be_nil
  end

  it 'has a default block length of 168 bytes' do
    _(Digest::KangarooTwelve.default.block_length).must_equal 168
    _(Digest::KangarooTwelve.default.new.block_length).must_equal 168
  end

  it 'has a default security level of 128' do
    _(Digest::KangarooTwelve.default.security_level).must_equal 128
    _(Digest::KangarooTwelve.default.new.security_level).must_equal 128
  end

  it 'produces valid hashes' do
    # KangarooTwelve(M=empty, C=empty, 32 bytes):
    _(Digest::KangarooTwelve[32].new.hexdigest('')).must_equal '1ac2d450fc3b4205d19da7bfca1b37513c0803577ac7167f06fe2ce1f0ef39e5'
    # KangarooTwelve(M=empty, C=empty, 64 bytes):
    _(Digest::KangarooTwelve[64].new.hexdigest('')).must_equal '1ac2d450fc3b4205d19da7bfca1b37513c0803577ac7167f06fe2ce1f0ef39e54269c056b8c82e48276038b6d292966cc07a3d4645272e31ff38508139eb0a71'
    # KangarooTwelve(M=empty, C=empty, 10032 bytes), last 32 bytes:
    _(Digest::KangarooTwelve[10_032].new.hexdigest('')[-64..-1]).must_equal 'e8dc563642f7228c84684c898405d3a834799158c079b12880277a1d28e2ff6d'

    # KangarooTwelve(M=pattern 0x00 to 0xFA for 17^i bytes, C=empty, 32 bytes):
    [
      [0, '2bda92450e8b147f8a7cb629e784a058efca7cf7d8218e02d345dfaa65244a1f'],
      [1, '6bf75fa2239198db4772e36478f8e19b0f371205f6a9a93a273f51df37122888'],
      [2, '0c315ebcdedbf61426de7dcf8fb725d1e74675d7f5327a5067f367b108ecb67c'],
      [3, 'cb552e2ec77d9910701d578b457ddf772c12e322e4ee7fe417f92c758f0d59d0'],
      [4, '8701045e22205345ff4dda05555cbb5c3af1a771c2b89baef37db43d9998b9fe'],
      [5, '844d610933b1b9963cbdeb5ae3b6b05cc7cbd67ceedf883eb678a0a8e0371682'],
      [6, '3c390782a8a4e89fa6367f72feaaf13255c8d95878481d3cd8ce85f58e880af8']
    ].each do |i, hash|
      m = get_repeated_0x00_to_0xfa(17**i)
      _(Digest::KangarooTwelve[32].new.hexdigest(m)).must_equal hash
    end
  end

  it 'produces valid hashes with customization strings' do
    # KangarooTwelve(M=i times byte 0xFF, C=pattern 0x00 to 0xFA for 41^j bytes, 32 bytes):
    [
      [0, 0, 'fab658db63e94a246188bf7af69a133045f46ee984c56e3c3328caaf1aa1a583'],
      [1, 1, 'd848c5068ced736f4462159b9867fd4c20b808acc3d5bc48e0b06ba0a3762ec4'],
      [3, 2, 'c389e5009ae57120854c2e8c64670ac01358cf4c1baf89447a724234dc7ced74'],
      [7, 3, '75d2f86a2e644566726b4fbcfc5657b9dbcf070c7b0dca06450ab291d7443bcf']
    ].each do |i, j, hash|
      m = get_repeated_0xff(i)
      c = get_repeated_0x00_to_0xfa(41**j)
      _(Digest::KangarooTwelve.implement(digest_length: 32, customization: c).new.hexdigest(m)).must_equal hash
    end
  end

  it 'produces valid KT128 boundary hashes' do
    # KT128(M=ptn(8191 bytes), C=empty, 32 bytes):
    m = get_repeated_0x00_to_0xfa(8191)
    _(Digest::KangarooTwelve[32].new.hexdigest(m)).must_equal '1b577636f723643e990cc7d6a659837436fd6a103626600eb8301cd1dbe553d6'

    # KT128(M=ptn(8192 bytes), C=empty, 32 bytes):
    m = get_repeated_0x00_to_0xfa(8192)
    _(Digest::KangarooTwelve[32].new.hexdigest(m)).must_equal '48f256f6772f9edfb6a8b661ec92dc93b95ebd05a08a17b39ae3490870c926c3'

    # KT128(M=ptn(8192 bytes), C=ptn(8189 bytes), 32 bytes):
    c = get_repeated_0x00_to_0xfa(8189)
    _(Digest::KangarooTwelve.implement(digest_length: 32,
                                       customization: c).new.hexdigest(m)).must_equal '3ed12f70fb05ddb58689510ab3e4d23c6c6033849aa01e1d8c220a297fedcd0b'

    # KT128(M=ptn(8192 bytes), C=ptn(8190 bytes), 32 bytes):
    c = get_repeated_0x00_to_0xfa(8190)
    _(Digest::KangarooTwelve.implement(digest_length: 32,
                                       customization: c).new.hexdigest(m)).must_equal '6a7c1b6a5cd0d8c9ca943a4a216cc64604559a2ea45f78570a15253d67ba00ae'
  end

  it 'produces valid KT256 hashes' do
    kt256 = ->(len){ Digest::KangarooTwelve.implement(security_level: 256, digest_length: len) }

    # KT256(M=empty, C=empty, 64 bytes):
    _(kt256[64].new.hexdigest('')).must_equal 'b23d2e9cea9f4904e02bec06817fc10ce38ce8e93ef4c89e6537076af8646404e3e8b68107b8833a5d30490aa33482353fd4adc7148ecb782855003aaebde4a9'
    # KT256(M=empty, C=empty, 128 bytes):
    _(kt256[128].new.hexdigest('')).must_equal 'b23d2e9cea9f4904e02bec06817fc10ce38ce8e93ef4c89e6537076af8646404e3e8b68107b8833a5d30490aa33482353fd4adc7148ecb782855003aaebde4a9b0925319d8ea1e121a609821ec19efea89e6d08daee1662b69c840289f188ba860f55760b61f82114c030c97e5178449608ccd2cd2d919fc7829ff69931ac4d0'
    # KT256(M=empty, C=empty, 10064 bytes), last 64 bytes:
    _(kt256[10_064].new.hexdigest('')[-128..-1]).must_equal 'ad4a1d718cf950506709a4c33396139b4449041fc79a05d68da35f1e453522e056c64fe94958e7085f2964888259b9932752f3ccd855288efee5fcbb8b563069'

    # KT256(M=pattern 0x00 to 0xFA for 17^i bytes, C=empty, 64 bytes):
    [
      [0,
       '0d005a194085360217128cf17f91e1f71314efa5564539d444912e3437efa17f82db6f6ffe76e781eaa068bce01f2bbf81eacb983d7230f2fb02834a21b1ddd0'],
      [1,
       '1ba3c02b1fc514474f06c8979978a9056c8483f4a1b63d0dccefe3a28a2f323e1cdcca40ebf006ac76ef0397152346837b1277d3e7faa9c9653b19075098527b'],
      [2,
       'de8ccbc63e0f133ebb4416814d4c66f691bbf8b6a61ec0a7700f836b086cb029d54f12ac7159472c72db118c35b4e6aa213c6562caaa9dcc518959e69b10f3ba'],
      [3,
       '647efb49fe9d717500171b41e7f11bd491544443209997ce1c2530d15eb1ffbb598935ef954528ffc152b1e4d731ee2683680674365cd191d562bae753b84aa5'],
      [4,
       'b06275d284cd1cf205bcbe57dccd3ec1ff6686e3ed15776383e1f2fa3c6ac8f08bf8a162829db1a44b2a43ff83dd89c3cf1ceb61ede659766d5ccf817a62ba8d'],
      [5,
       '9473831d76a4c7bf77ace45b59f1458b1673d64bcd877a7c66b2664aa6dd149e60eab71b5c2bab858c074ded81ddce2b4022b5215935c0d4d19bf511aeeb0772'],
      [6,
       '0652b740d78c5e1f7c8dcc1777097382768b7ff38f9a7a20f29f413bb1b3045b31a5578f568f911e09cf44746da84224a5266e96a4a535e871324e4f9c7004da']
    ].each do |i, hash|
      m = get_repeated_0x00_to_0xfa(17**i)
      _(kt256[64].new.hexdigest(m)).must_equal hash
    end
  end

  it 'produces valid KT256 hashes with customization strings' do
    # KT256(M=i times byte 0xFF, C=pattern 0x00 to 0xFA for 41^j bytes, 64 bytes):
    [
      [0, 0,
       '9280f5cc39b54a5a594ec63de0bb99371e4609d44bf845c2f5b8c316d72b159811f748f23e3fabbe5c3226ec96c62186df2d33e9df74c5069ceecbb4dd10eff6'],
      [1, 1,
       '47ef96dd616f200937aa7847e34ec2feae8087e3761dc0f8c1a154f51dc9ccf845d7adbce57ff64b639722c6a1672e3bf5372d87e00aff89be97240756998853'],
      [3, 2,
       '3b48667a5051c5966c53c5d42b95de451e05584e7806e2fb765eda959074172cb438a9e91dde337c98e9c41bed94c4e0aef431d0b64ef2324f7932caa6f54969'],
      [7, 3,
       'e0911cc00025e1540831e266d94add9b98712142b80d2629e643aac4efaf5a3a30a88cbf4ac2a91a2432743054fbcc9897670e86ba8cec2fc2ace9c966369724']
    ].each do |i, j, hash|
      m = get_repeated_0xff(i)
      c = get_repeated_0x00_to_0xfa(41**j)
      _(Digest::KangarooTwelve.implement(security_level: 256, digest_length: 64,
                                         customization: c).new.hexdigest(m)).must_equal hash
    end
  end

  it 'raises errors on invalid parameters' do
    _{ Digest::KangarooTwelve.implement(security_level: 192) }.must_raise ArgumentError
    _{ Digest::KangarooTwelve.implement(security_level: 512) }.must_raise ArgumentError
    _{ Digest::KangarooTwelve.implement(security_level: 0) }.must_raise ArgumentError
    _{ Digest::KangarooTwelve[0] }.must_raise ArgumentError
    _{ Digest::KangarooTwelve[-1] }.must_raise ArgumentError
    _{ Digest::KangarooTwelve.implement(digest_length: 0) }.must_raise ArgumentError
    _{ Digest::KangarooTwelve.implement(customization_hex: 'zzzz') }.must_raise ArgumentError
    _{ Digest::KangarooTwelve.implement(customization: 'ab', customization_hex: '6162') }.must_raise ArgumentError
  end

  it 'implements correct attributes for K12_256' do
    _(Digest::K12_256.block_length).must_equal 168
    _(Digest::K12_256.new.block_length).must_equal 168
    _(Digest::K12_256.digest_length).must_equal 32
    _(Digest::K12_256.new.digest_length).must_equal 32
    _(Digest::K12_256.security_level).must_equal 128
    _(Digest::K12_256.new.security_level).must_equal 128
    assert_nil Digest::K12_256.customization
    assert_nil Digest::K12_256.new.customization
  end

  it 'implements correct attributes for K12_512' do
    _(Digest::K12_512.block_length).must_equal 136
    _(Digest::K12_512.new.block_length).must_equal 136
    _(Digest::K12_512.digest_length).must_equal 64
    _(Digest::K12_512.new.digest_length).must_equal 64
    _(Digest::K12_512.security_level).must_equal 256
    _(Digest::K12_512.new.security_level).must_equal 256
    assert_nil Digest::K12_512.customization
    assert_nil Digest::K12_512.new.customization
  end

  it 'produces identical digests when streaming across chunk boundaries' do
    msg = get_repeated_0x00_to_0xfa(25_000)
    digest = Digest::KangarooTwelve[32].new

    [1, 137, 8191, 8192, 5000, 3479].inject(0) do |offset, size|
      digest.update(msg.byteslice(offset, size))
      offset + size
    end

    _(digest.hexdigest).must_equal Digest::KangarooTwelve[32].hexdigest(msg)
    _(digest.reset.hexdigest).must_equal Digest::KangarooTwelve[32].hexdigest('')
  end

  it 'allows continued updates after calling digest/hexdigest' do
    d = Digest::KangarooTwelve[32].new

    first = d.update('1234').digest
    first_hex = d.hexdigest
    _(first).must_equal Digest::KangarooTwelve[32].digest('1234')
    _(first_hex).must_equal Digest::KangarooTwelve[32].hexdigest('1234')

    second = d.update('5678').digest
    second_hex = d.hexdigest
    _(second).must_equal Digest::KangarooTwelve[32].digest('12345678')
    _(second_hex).must_equal Digest::KangarooTwelve[32].hexdigest('12345678')
  end

  it 'must have properly defined constants' do
    _(Digest::KangarooTwelve::CHUNK_SIZE).must_equal 8192
    _(Digest::KangarooTwelve::DEFAULT_DIGEST_LENGTH).must_equal 64
    _(Digest::KangarooTwelve::DEFAULT_SECURITY_LEVEL).must_equal 128
    _(Digest::KangarooTwelve::VERSION).must_match(/\A\d+\.\d+\.\d+/)
  end

  it 'can automatically create names for implementations that have customization strings' do
    expected_name = "KT128_512_#{Digest::KangarooTwelve[8].hexdigest('secret').upcase}"
    _(Digest::KangarooTwelve.implement(c: 'secret').name).must_match expected_name
  end

  it 'raises NameError on invalid class names' do
    ['', 'lowercase', '123StartsWithDigit', 'Invalid-Char', 'Invalid::Namespace', 'With Space',
     '@ivar_name', '$gvar_name'].each do |invalid_name|
      _{ Digest::KangarooTwelve.implement(n: invalid_name) }.must_raise(NameError)
    end
  end
end
