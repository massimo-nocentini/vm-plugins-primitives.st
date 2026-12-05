"
I test `CallbackKitRegistry`: indices from 1, reused after a removal, growth, the errors.
"
Class {
	#name : 'CallbackKitRegistryTest',
	#superclass : 'TestCase',
	#category : 'CallbackKit-Tests',
	#package : 'CallbackKit-Tests'
}

{ #category : 'tests' }
CallbackKitRegistryTest >> testAddAndAt [

	| registry blocks |
	registry := CallbackKitRegistry new.
	self assert: registry isEmpty.
	blocks := (1 to: 20) collect: [ :i | [ i ] ].
	blocks doWithIndex: [ :each :i | self assert: (registry add: each) equals: i ].
	self assert: registry size equals: 20.
	blocks doWithIndex: [ :each :i | self assert: (registry at: i) == each ].
	self assert: ((registry at: 7) valueWithArguments: #(  )) equals: 7
]

{ #category : 'tests' }
CallbackKitRegistryTest >> testAtWithoutABlock [

	| registry |
	registry := CallbackKitRegistry with: [ 1 ].
	#( 0 2 -1 100 ) do: [ :index |
		self deny: (registry includesIndex: index).
		self should: [ registry at: index ] raise: CallbackKitError ].
	self deny: (registry includesIndex: nil).
	self should: [ registry add: nil ] raise: CallbackKitError
]

{ #category : 'tests' }
CallbackKitRegistryTest >> testDoWithIndex [

	| registry seen |
	registry := CallbackKitRegistry new.
	registry add: #a; add: #b; add: #c.
	registry removeAt: 2.
	seen := OrderedCollection new.
	registry doWithIndex: [ :each :index | seen add: index -> each ].
	self assert: seen asArray equals: { 1 -> #a. 3 -> #c }
]

{ #category : 'tests' }
CallbackKitRegistryTest >> testRemoveAtReusesTheIndex [

	| registry a b c |
	registry := CallbackKitRegistry new.
	a := [ #a ].
	b := [ #b ].
	c := [ #c ].
	registry add: a; add: b; add: c.
	self assert: (registry removeAt: 2) == b.
	self assert: (registry removeAt: 2) isNil.
	self deny: (registry includesIndex: 2).
	self assert: registry size equals: 2.
	self should: [ registry at: 2 ] raise: CallbackKitError.
	self assert: (registry add: b) equals: 2.
	self assert: (registry add: [ #d ]) equals: 4.
	self assert: registry size equals: 4.
	#( 1 2 3 4 ) do: [ :index | registry removeAt: index ].
	self assert: registry isEmpty.
	self assert: (registry add: a) equals: 1
]
