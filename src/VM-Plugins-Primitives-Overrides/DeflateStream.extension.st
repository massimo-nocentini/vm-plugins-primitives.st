Extension { #name : 'DeflateStream' }

{ #category : '*VM-Plugins-Primitives-Overrides' }
DeflateStream >> updateHashTable: table delta: delta [
	"Override of Pharo's method (VM-Plugins-Primitives-Overrides): the primitive of the ZipPlugin, which Pharo 12 to 14 call here and Pharo 15 no longer does. The code after it is Pharo's, the same in Pharo 12 to 15; it runs when the VM has no ZipPlugin, and when the primitive fails (a table that is not a WordArray, a negative delta, a read-only table)"

	<primitive: 'primitiveDeflateUpdateHashTable' module: 'ZipPlugin'>
	| pos |
	1 to: table size do:[:i|
		"Discard entries that are out of range"
		(pos := table at: i) >= delta
			ifTrue:[table at: i put: pos - delta]
			ifFalse:[table at: i put: 0]]
]
