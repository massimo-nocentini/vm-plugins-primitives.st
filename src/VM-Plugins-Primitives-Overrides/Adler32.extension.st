Extension { #name : 'Adler32' }

{ #category : '*VM-Plugins-Primitives-Overrides' }
Adler32 class >> update: adler from: start to: stop in: aCollection [
	"Update crc using the Adler32 checksum technique from RFC1950"
"
        unsigned long s1 = adler & 0xffff;
        unsigned long s2 = (adler >> 16) & 0xffff;
        int n;

        for (n = 0; n < len; n++) {
          s1 = (s1 + buf[n]) % BASE;
          s2 = (s2 + s1)     % BASE;
        }
        return (s2 << 16) + s1;
"

	"Override of Pharo's method (VM-Plugins-Primitives-Overrides): the Adler-32 of the ZipPlugin, which Pharo 12 to 14 call here and Pharo 15 no longer does. The code after it is Pharo's, the same in Pharo 12 to 15; it runs when the VM has no ZipPlugin, and when the primitive fails (an empty range, a sum of more than 32 bits, a collection that is not of bytes)"

	<primitive: 'primitiveUpdateAdler32' module: 'ZipPlugin'>
	| s1 s2 |
	s1 := adler bitAnd: 16rFFFF.
	s2 := (adler bitShift: -16) bitAnd: 16rFFFF.
	start to: stop do: [ :n | | b |
		b := aCollection byteAt: n.
		s1 := (s1 + b) \\ 65521.
		s2 := (s2 + s1) \\ 65521. ].
	^(s2 bitShift: 16) + s1
]
