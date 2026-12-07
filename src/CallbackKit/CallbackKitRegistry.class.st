"
I hold the blocks a library may call back, by index: the C side of a plugin keeps only my indices (integer tags, rule R-K5 of pharo-vm's `docs/CallbackKit.md`), and a request names its block by one of them (`CallbackKitOperation>>#requestTag`). A plugin's Smalltalk side keeps one of me per library handle (a SQLite connection, a PCRE2 match context), so that the blocks are dropped with it.

- `add: aBlock` answers the index of aBlock (1 or more; the index of a removed block is used again);
- `at: index` answers the block, or signals `CallbackKitError` when no block is registered at index;
- `removeAt: index` drops it and answers it (nil when there was none);
- `size` is the number of blocks registered, `includesIndex:` whether index holds one.

Any object that answers `valueWithArguments:` may be registered. I am not shared between processes without a lock: the Smalltalk side that owns me registers its blocks under its own (sqlite.st's connection Mutex).
"
Class {
	#name : 'CallbackKitRegistry',
	#superclass : 'Object',
	#instVars : [
		'slots',
		'tally',
		'top',
		'free'
	],
	#category : 'CallbackKit',
	#package : 'CallbackKit'
}

{ #category : 'instance creation' }
CallbackKitRegistry class >> with: aBlock [
	"A registry holding aBlock at index 1"

	^ self new
		  add: aBlock;
		  yourself
]

{ #category : 'adding' }
CallbackKitRegistry >> add: aBlock [
	"Register aBlock (not nil) and answer its index, 1 or more"

	| index |
	aBlock ifNil: [ ^ CallbackKitError signal: 'nil cannot be registered as a block' ].
	free isEmpty
		ifTrue: [
			top = slots size ifTrue: [ slots := slots grownBy: slots size ].
			index := top := top + 1 ]
		ifFalse: [ index := free removeLast ].
	slots at: index put: aBlock.
	tally := tally + 1.
	^ index
]

{ #category : 'accessing' }
CallbackKitRegistry >> at: index [
	"The block registered at index (the tag of a request)"

	(index >= 1 and: [ index <= top ]) ifTrue: [ (slots at: index) ifNotNil: [ :block | ^ block ] ].
	^ CallbackKitError signal: 'no block is registered at the index ' , index printString
]

{ #category : 'enumerating' }
CallbackKitRegistry >> doWithIndex: aBlock [
	"aBlock value: each registered block value: its index"

	slots doWithIndex: [ :each :index | each ifNotNil: [ aBlock value: each value: index ] ]
]

{ #category : 'testing' }
CallbackKitRegistry >> includesIndex: index [

	^ index isInteger and: [ index >= 1 and: [ index <= top and: [ (slots at: index) notNil ] ] ]
]

{ #category : 'initialization' }
CallbackKitRegistry >> initialize [

	super initialize.
	slots := Array new: 4.
	tally := top := 0.
	free := OrderedCollection new
]

{ #category : 'testing' }
CallbackKitRegistry >> isEmpty [

	^ self size = 0
]

{ #category : 'removing' }
CallbackKitRegistry >> removeAt: index [
	"Drop the block registered at index and answer it, or nil when there was none"

	| block |
	(self includesIndex: index) ifFalse: [ ^ nil ].
	block := slots at: index.
	slots at: index put: nil.
	tally := tally - 1.
	tally = 0
		ifTrue: [
			free removeAll.
			top := 0 ]
		ifFalse: [ free addLast: index ].
	^ block
]

{ #category : 'accessing' }
CallbackKitRegistry >> size [
	"The number of blocks registered"

	^ tally
]
