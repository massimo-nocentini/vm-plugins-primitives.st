"
I check the overrides of the regex matcher (`RxmBranch>>#matchAgainst:`, `RxmPredicate>>#matchAgainst:`, `RxmSubstring>>#matchAgainst:`, `RxmLookahaed>>#matchAgainst:`, `RxMatcher>>#searchStream:` and `#proceedSearchingStream:`): every answer of the API of `RxMatcher` (matches, prefixes, searches, subexpressions and the positions of the markers, `matchesIn:`, `matchingRangesIn:`, copies with replaced or translated matches, splits, streams), and of the regex methods of String, is the one of Pharo's code, which the same overrides run with `VMPrimitiveOverrides hidden: true`. The patterns are those of the image's methods and of its tests, the delimiters of Microdown, and random ones; the texts are class comments, the strings of those methods, Microdown documents and random strings. The Microdown documents are also parsed both ways, and their trees compared. The blocks that `RxMatchOptimizer>>#usePrefixMap` puts in place of the one of Pharo's `prefixTester` are compared with Pharo's on every character up to 1100 and on objects that answer true to `isCharacter` without being Characters (`VMPrimitiveOverridesCharacterLike`, a FileReference), which are also searched for in streams; the messages that the stream APIs send to a stream (`VMPrimitiveOverridesLogStream`) are those of Pharo's code, but for the number of `position` queries; a test checks which uses of a matcher replace Pharo's block (only a search, after 16 positions), and one compares times: a group repeated over a long text (the markers are moved, not copied). The overrides need no plugin: nothing is skipped.
"
Class {
	#name : 'VMPrimitiveOverridesRegexTest',
	#superclass : 'TestCase',
	#category : 'VM-Plugins-Primitives-Overrides-Tests',
	#package : 'VM-Plugins-Primitives-Overrides-Tests'
}

{ #category : 'helpers' }
VMPrimitiveOverridesRegexTest >> assertSame: pattern on: texts [
	"Assert that both ways answer the same to pattern, case sensitive and not, on each of texts"

	#( false true ) do: [ :ignoreCase |
		texts do: [ :text |
			| pharo fast |
			pharo := self pharo: [ self signatureOf: pattern ignoreCase: ignoreCase on: text ].
			fast := self signatureOf: pattern ignoreCase: ignoreCase on: text.
			self
				assert: fast = pharo
				description: [ 'regex ' , pattern printString , ' ignoreCase ' , ignoreCase printString , ' on ' , (text first: (text size min: 60)) printString , ': ' , fast printString , ' instead of ' , pharo printString ] ] ]
]

{ #category : 'helpers' }
VMPrimitiveOverridesRegexTest >> attempt: aBlock [
	"The value of aBlock, or the class and the text of its error"

	^ aBlock
		  on: Error
		  do: [ :error | error return: { #error. error class name. error messageText asString } ]
]

{ #category : 'running' }
VMPrimitiveOverridesRegexTest >> defaultTimeLimit [

	^ 15 minutes
]

{ #category : 'data' }
VMPrimitiveOverridesRegexTest >> imagePatterns [
	"The strings that are valid regexes among the literals of the methods that send the regex methods (except those of Regex-Core itself, and those of the packages of pcre2.st, whose patterns are PCRE2's and whose tests hold patterns that backtrack exponentially in Rx, which has no match limit), of the tests of Regex-Core, and the delimiters of Microdown, its regex of all the delimiters and its regexNot:"

	| patterns |
	patterns := Set new.
	#( #asRegex #asRegexIgnoringCase #matchesRegex: #matchesRegexIgnoringCase: #copyWithRegex:matchesReplacedWith: #copyWithRegex:matchesTranslatedUsing: #allRangesOfRegexMatches: #regex:matchesDo: #regex:matchesCollect: #allRegexMatches: #prefixMatchesRegex: #prefixMatchesRegexIgnoringCase: #forString: #forString:ignoreCase: #matchesIn: #matchingRangesIn: #search: )
		do: [ :selector |
			(SystemNavigation default allSendersOf: selector) do: [ :method |
				| packageName |
				packageName := method methodClass package name.
				(packageName = 'Regex-Core' or: [ packageName beginsWith: 'PCRE2' ]) ifFalse: [ patterns addAll: (self patternsIn: method) ] ] ].
	(PackageOrganizer default packageNamed: 'Regex-Core-Tests' ifAbsent: [ nil ]) ifNotNil: [ :package |
		package methods do: [ :method | patterns addAll: (self patternsIn: method) ] ].
	(Smalltalk globals at: #MicInlineDelimiter ifAbsent: [ nil ]) ifNotNil: [ :delimiter |
		| each |
		each := delimiter all collect: [ :one | one markupAsRegex ].
		patterns addAll: each.
		patterns add: (each joinUsing: '|').
		#( 'ab' '**' '`' ) do: [ :string | patterns add: (delimiter regexNot: string) ] ].
	^ (patterns select: [ :each | self isRegex: each ]) asSortedCollection asArray
]

{ #category : 'data' }
VMPrimitiveOverridesRegexTest >> imageTexts [
	"Texts of at most 1500 characters (the regexes of the image that repeat groups match in a time quadratic in the length of the text, both ways): the comments of 16 classes of the image, spread over those of 20 to 1500 characters, the literal strings of the methods of imagePatterns, and the first pieces of the Microdown documents of microdownTexts"

	| comments strings |
	comments := ((Smalltalk allClasses select: [ :each | each comment notNil and: [ each comment size between: 20 and: 1500 ] ])
		             asSortedCollection: [ :a :b | a name <= b name ]) asArray.
	comments := (1 to: comments size by: (comments size // 16 max: 1)) collect: [ :index | (comments at: index) comment ].
	strings := String new writeStream.
	self imagePatterns do: [ :each | strings nextPutAll: each; cr; lf ].
	^ comments , (self pieces: strings contents) , (self microdownTexts flatCollect: [ :each | (self pieces: each) first: ((self pieces: each) size min: 4) ])
]

{ #category : 'helpers' }
VMPrimitiveOverridesRegexTest >> isRegex: aString [

	^ [
	  RxParser new parse: aString.
	  true ]
		  on: Error
		  do: [ :error | error return: false ]
]

{ #category : 'data' }
VMPrimitiveOverridesRegexTest >> microdownTexts [
	"Microdown documents: the comments of the classes of Microdown (Microdown's own documentation), as one document, and a document of every construct that its inline parser takes"

	| comments |
	comments := String new writeStream.
	(PackageOrganizer default packageNamed: 'Microdown' ifAbsent: [ nil ]) ifNotNil: [ :package |
		(package definedClasses asSortedCollection: [ :a :b | a name <= b name ]) do: [ :each |
			comments nextPutAll: '# '; nextPutAll: each name; cr; cr; nextPutAll: (each comment ifNil: [ '' ]); cr; cr ] ].
	^ {
		  comments contents.
		  ('# Title *it* **bold** `code` ~strike~
- item *a* **b** [link](http://x.y/z) _u_ __bb__
- ![figure](file://a.png) {{raw}} {!c!} $x^2$ <br>
1. one *@anchor@* http://pharo.org)  @*ref*@ %comment
para \*escaped\* **unclosed *mixed* `a`b` [x](y) **' ) } select: [ :each | each notEmpty ]
]

{ #category : 'helpers' }
VMPrimitiveOverridesRegexTest >> pieces: aString [
	"aString cut, at line ends, into pieces of about 1000 characters, at most 1500"

	| pieces piece |
	pieces := OrderedCollection new.
	piece := String new writeStream.
	aString lines do: [ :line |
		piece nextPutAll: (line first: (line size min: 1400)); cr.
		piece position >= 1000 ifTrue: [
			pieces add: piece contents.
			piece := String new writeStream ] ].
	piece position > 0 ifTrue: [ pieces add: piece contents ].
	^ pieces asArray
]

{ #category : 'helpers' }
VMPrimitiveOverridesRegexTest >> pharo: aBlock [
	"The value of aBlock when the overrides run Pharo's code"

	| hidden |
	hidden := VMPrimitiveOverrides hidden.
	VMPrimitiveOverrides hidden: true.
	^ aBlock ensure: [ VMPrimitiveOverrides hidden: hidden ]
]

{ #category : 'helpers' }
VMPrimitiveOverridesRegexTest >> patternsIn: aCompiledMethod [

	^ aCompiledMethod literals select: [ :each | each isString and: [ each isSymbol not and: [ each size between: 1 and: 400 ] ] ]
]

{ #category : 'data' }
VMPrimitiveOverridesRegexTest >> randomPattern: random depth: depth [
	"A random regex and whether it can match the empty string: atoms (characters, classes, escapes, anchors, groups, lookaheads), quantified only when they cannot match the empty string (Rx loops forever on those), with {m,n} only for an atom that is not a group (Rx builds {m,n} by copying the chain of links of the atom, and loops forever on a group with * or + inside, which is a cycle), concatenated and alternated"

	| branches nullable |
	branches := (1 to: (random nextInteger: 2)) collect: [ :b |
		            | pieces |
		            pieces := (1 to: (random nextInteger: 3)) collect: [ :p | self randomPiece: random depth: depth ].
		            { (String streamContents: [ :stream | pieces do: [ :each | stream nextPutAll: each first ] ]). (pieces allSatisfy: [ :each | each last ]) } ].
	nullable := branches anySatisfy: [ :each | each last ].
	^ { ((branches collect: [ :each | each first ]) joinUsing: '|'). nullable }
]

{ #category : 'data' }
VMPrimitiveOverridesRegexTest >> randomPiece: random depth: depth [

	| atom kind quantifier |
	kind := random nextInteger: (depth > 0 ifTrue: [ 12 ] ifFalse: [ 9 ]).
	atom := kind <= 4
		        ifTrue: [ { (#( 'a' 'b' 'c' 'ab' 'A' ' ' '\.' '1' ) , self wideAtoms at: (random nextInteger: 8 + self wideAtoms size)). false } ]
		        ifFalse: [
			        kind <= 7
				        ifTrue: [ { (#( '.' '[ab]' '[^a]' '[a-c]' '\w' '\d' '\s' '\W' '[[:alpha:]]' ':isVowel:' '[^[:space:]]' ) at: (random nextInteger: 11)). false } ]
				        ifFalse: [
					        kind <= 9
						        ifTrue: [ { (#( '^' '$' '\b' '\B' '\<' '\>' ) at: (random nextInteger: 6)). true } ]
						        ifFalse: [
							        | inner |
							        inner := self randomPattern: random depth: depth - 1.
							        kind = 12
								        ifTrue: [ { ('(?' , (String with: (Character value: 33)) , inner first , ')'). true } ]
								        ifFalse: [ { ('(' , inner first , ')'). inner last } ] ] ] ].
	atom last ifTrue: [ ^ atom ].
	quantifier := kind <= 7
		              ifTrue: [ #( '' '' '' '*' '+' '?' '{2}' '{1,2}' '{0,2}' '{2,}' ) at: (random nextInteger: 10) ]
		              ifFalse: [ #( '' '' '*' '+' '?' ) at: (random nextInteger: 5) ].
	^ { (atom first , quantifier). (#( '*' '?' '{0,2}' ) includes: quantifier) }
]

{ #category : 'data' }
VMPrimitiveOverridesRegexTest >> randomString: random [
	"A string of 0 to 10 characters, mostly a and b, with others that the random regexes name, line ends, and wideCharacters"

	| alphabet |
	alphabet := 'aabbcAB 1_.' , (String with: Character cr with: Character lf) , self wideCharacters.
	^ String streamContents: [ :stream |
		  (random nextInteger: 11) - 1 timesRepeat: [ stream nextPut: (alphabet at: (random nextInteger: alphabet size)) ] ]
]

{ #category : 'helpers' }
VMPrimitiveOverridesRegexTest >> signatureOf: pattern ignoreCase: ignoreCase on: text [
	"What the API of RxMatcher answers for pattern on text, and what it leaves in the matcher (its last result, the subexpressions and the positions of the markers, its position): a fresh matcher for each message, and errors as their class and text"

	| matcher state |
	matcher := [ RxMatcher forString: pattern ignoreCase: ignoreCase ].
	state := [ :m |
	         {
		         m lastResult.
		         (self attempt: [ m position ]).
		         ((1 to: m subexpressionCount) collect: [ :index |
			          {
				          (self attempt: [ m subexpression: index ]).
				          (self attempt: [ m subexpressions: index ]).
				          (self attempt: [ (m subBeginning: index) asArray ]).
				          (self attempt: [ (m subEnd: index) asArray ]) } ]) } ].
	^ self attempt: [
		  {
			  (self attempt: [ | m | m := matcher value. { m matches: text. state value: m } ]).
			  (self attempt: [ | m | m := matcher value. { m matchesPrefix: text. state value: m } ]).
			  (self attempt: [ | m | m := matcher value. { m search: text. state value: m } ]).
			  (self attempt: [ | m s | m := matcher value. s := text readStream. s next: (text size min: 3). { m searchStream: s. s position. state value: m } ]).
			  (self attempt: [ | m | m := matcher value. { (m matchesIn: text) asArray. state value: m } ]).
			  (self attempt: [ | m | m := matcher value. { (m matchingRangesIn: text) asArray. state value: m } ]).
			  (self attempt: [ | m | m := matcher value. { (m matchesIn: text collect: [ :each | each size ]) asArray. state value: m } ]).
			  (self attempt: [ | m | m := matcher value. { m copy: text replacingMatchesWith: '<>'. state value: m } ]).
			  (self attempt: [ | m | m := matcher value. { m copy: text translatingMatchesUsing: [ :each | '<' , each reversed , '>' ]. state value: m } ]).
			  (self attempt: [ | m s | m := matcher value. s := text readStream. s next: (text size min: 2). { (m matchesOnStream: s) asArray. s position. state value: m } ]).
			  (self attempt: [ | m pairs | m := matcher value. pairs := OrderedCollection new. m split: text indicesDo: [ :start :stop | pairs add: start -> stop ]. { pairs asArray. state value: m } ]).
			  (self attempt: [ | m s | m := matcher value. s := WriteStream on: String new. m copyStream: text readStream to: s replacingMatchesWith: '#'. { s contents. state value: m } ]).
			  (self attempt: [ | m | m := matcher value. { m matches: text. m search: text. m matchesPrefix: text. (m matchesIn: text) asArray. m search: text. state value: m } ]).
			  (self attempt: [
				   ignoreCase
					   ifTrue: [ { text matchesRegexIgnoringCase: pattern. text prefixMatchesRegexIgnoringCase: pattern } ]
					   ifFalse: [
						   {
							   (text matchesRegex: pattern).
							   (text prefixMatchesRegex: pattern).
							   (text copyWithRegex: pattern matchesReplacedWith: '_').
							   (text copyWithRegex: pattern matchesTranslatedUsing: [ :each | each asUppercase ]).
							   (text allRangesOfRegexMatches: pattern) asArray.
							   (text allRegexMatches: pattern) asArray.
							   (text regex: pattern matchesCollect: [ :each | each size ]) asArray } ] ]) } ]
]

{ #category : 'tests' }
VMPrimitiveOverridesRegexTest >> testImagePatterns [
	"The regexes of the image on the texts of the image; those that repeat a group or begin with .* on the texts of at most 300 characters (they take a time quadratic or cubic in the length of the text, both ways)"

	| texts short |
	texts := self imageTexts.
	short := texts select: [ :each | each size <= 300 ].
	self imagePatterns do: [ :pattern |
		self assertSame: pattern on: (((pattern includesSubstring: ')*') or: [ pattern includesSubstring: '.*' ])
				 ifTrue: [ short ]
				 ifFalse: [ texts ]) ]
]

{ #category : 'tests' }
VMPrimitiveOverridesRegexTest >> testMicrodownParse [
	"Microdown's documents parse to the same trees (compared as STON, without the debugId of their roots, a count of the parses), or fail with the same error (the inline parser of Pharo 12 fails on the second document)"

	| parser |
	parser := Smalltalk globals at: #Microdown ifAbsent: [ ^ self skip: 'no Microdown' ].
	self microdownTexts do: [ :text |
		| pharo fast |
		pharo := self pharo: [ self attempt: [ self withoutDebugIds: (STON toString: (parser parse: text)) ] ].
		fast := self attempt: [ self withoutDebugIds: (STON toString: (parser parse: text)) ].
		self assert: fast equals: pharo ]
]

{ #category : 'tests' }
VMPrimitiveOverridesRegexTest >> testKnownAnswers [
	"Answers of Pharo 15, both ways: of alternatives that end at the same place, the first, the last repetition of a group, every repetition, the positions of the markers, a lookahead, a copy"

	{ [ :block | block value ]. [ :block | self pharo: block ] } do: [ :way |
		way value: [
			| matcher |
			matcher := '(a|ab)(c|bcd)(d*)' asRegex.
			self assert: (matcher search: 'xabcd').
			self assert: (matcher subexpression: 1) equals: 'abcd'.
			self assert: (matcher subexpression: 2) equals: 'a'.
			self assert: (matcher subexpression: 3) equals: 'bcd'.
			self assert: (matcher subexpression: 4) equals: ''.
			matcher := '(\w)+' asRegex.
			self assert: (matcher matches: 'abc').
			self assert: (matcher subexpressions: 2) equals: #( 'a' 'b' 'c' ).
			self assert: (matcher subBeginning: 2) asArray equals: #( 0 1 2 ).
			self assert: (matcher subEnd: 2) asArray equals: #( 1 2 3 ).
			self assert: (('a(?' , (String with: (Character value: 33)) , 'b)') asRegex matchesIn: 'ab ac a') asArray equals: #( 'a' 'a' ).
			self assert: ('[0-9]+' asRegex copy: 'a1b22c' replacingMatchesWith: '#') equals: 'a#b#c'.
			self assert: ('[a-z]+@[a-z]+\.com' asRegex matchingRangesIn: 'x ab@cd.com, e@f.com') asArray equals: { 3 to: 11. 14 to: 20 } ] ]
]

{ #category : 'helpers' }
VMPrimitiveOverridesRegexTest >> assertTimeOf: aBlock atMost: aNumber [
	"Assert that aBlock runs, with the overrides, in at most aNumber times the time it takes with Pharo's code: the shortest of 5 runs each way, the two ways in turn; measured up to 3 times, so that another process that takes the processor during one measure does not fail the test"

	| pharo fast |
	aBlock value.
	self pharo: aBlock.
	3 timesRepeat: [
		pharo := fast := SmallInteger maxVal.
		5 timesRepeat: [
			Smalltalk garbageCollectMost.
			pharo := pharo min: (self microsecondsToRun: [ self pharo: aBlock ]).
			Smalltalk garbageCollectMost.
			fast := fast min: (self microsecondsToRun: aBlock) ].
		fast <= (pharo * aNumber) ifTrue: [ ^ self assert: true ] ].
	self
		assert: fast <= (pharo * aNumber)
		description: [ 'the overrides took ' , fast printString , ' us, Pharo''s code ' , pharo printString , ' us (at most ' , aNumber printString , ' times)' ]
]

{ #category : 'helpers' }
VMPrimitiveOverridesRegexTest >> microsecondsToRun: aBlock [

	| start |
	start := Time microsecondClockValue.
	aBlock value.
	^ Time microsecondClockValue - start
]

{ #category : 'data' }
VMPrimitiveOverridesRegexTest >> prefixPatterns [
	"Regexes that begin with one of several characters (the prefixes of RxMatchOptimizer): Characters below 128, below 256 (233 and 255, whose upper case is 376), and above (256, 945), and two that become one in upper case"

	| wide |
	wide := self wideCharacters.
	^ {
		  '[a-z]+@[a-z]+\.com'. '[0-9]+'. 'a|b'. 'ab|cd|ef'. '[a-zA-Z_]x'. '[aA]b'. 'x|y|[0-9]'. '(cat|dog|bird)+x'.
		  ('[' , (wide first: 2) , ']').
		  ('[' , (String with: (wide at: 2) with: (wide at: 3)) , ']').
		  ('(' , (String with: (wide at: 4)) , '|b)').
		  ('[' , wide , 'a]') }
]

{ #category : 'data' }
VMPrimitiveOverridesRegexTest >> prefixProbes [
	"The objects the prefix testers are tried on: every Character up to 1100 and some above, and objects that are not Characters (a stream on an Array gives them), among them two that answer true to isCharacter (a FileReference of a character device, on Unix, and a VMPrimitiveOverridesCharacterLike)"

	^ ((0 to: 1100) , #( 7838 8364 65313 65345 66560 ) collect: [ :each | Character value: each ]) , { 3. 'a'. #a. 1.5 } , self characterLikes
]

{ #category : 'data' }
VMPrimitiveOverridesRegexTest >> characterLikes [
	"Objects that are not Characters and answer true to isCharacter: a VMPrimitiveOverridesCharacterLike, and a FileReference of /dev/null (a character device on Unix; FileReference>>#isCharacter asks the file system)"

	^ { VMPrimitiveOverridesCharacterLike new. '/dev/null' asFileReference }
]

{ #category : 'tests' }
VMPrimitiveOverridesRegexTest >> testCharacterLikes [
	"A matcher searches a stream of objects that answer true to isCharacter without being Characters as Pharo's code does, also after 16 positions, once the optimizer looks the leading characters up in its map, and also when it searches again with VMPrimitiveOverrides hidden after that"

	| mapped |
	mapped := 0.
	#( false true ) do: [ :ignoreCase |
		self prefixPatterns do: [ :pattern |
			self characterLikes do: [ :other |
				| elements answer pharo matcher |
				elements := (Array new: 20 withAll: $~) , { other } , (self wideCharacters first: 1) , #( $a $b $0 $~ ) , { other. $c. $~ }.
				answer := [ :aMatcher |
				          self attempt: [
					          | stream |
					          stream := elements readStream.
					          {
						          (aMatcher searchStream: stream).
						          stream position.
						          (aMatcher searchStream: stream).
						          stream position.
						          (aMatcher matchesIn: elements) asArray } ] ].
				pharo := self pharo: [ answer value: (RxMatcher forString: pattern ignoreCase: ignoreCase) ].
				matcher := RxMatcher forString: pattern ignoreCase: ignoreCase.
				self
					assert: (answer value: matcher) equals: pharo;
					assert: (self pharo: [ answer value: matcher ]) equals: pharo.
				((matcher instVarNamed: 'startOptimizer') instVarNamed: 'testBlock') method selector == #prefixMapTesterOn:map: ifTrue: [ mapped := mapped + 1 ] ] ] ].
	self assert: mapped > 0
]

{ #category : 'tests' }
VMPrimitiveOverridesRegexTest >> testStreamQueries [
	"The overrides read the stream as Pharo's code does: the same next, peek, atEnd, position:, skip:, back and upToEnd, in the same order and with the same arguments, for every stream API of RxMatcher. Only the number of position queries differs: the links no longer save the position of the stream before they try (RxMatcher>>#currentState)"

	| wide texts patterns apis |
	wide := self wideCharacters.
	texts := {
		         ''. 'a'. 'b'. 'abc'. (String new: 24 withAll: $x) , 'ab'. (String new: 20 withAll: $q) , 'cd foo q w'.
		         (String new: 40 withAll: $y) , 'ababab ab'. 'xxxxxxxxxxxxxxxxxyxxy'. 'aaaa bbbb cccc dddd aaa'.
		         (WideString new: 20 withAll: wide first) , wide , 'abc' }.
	patterns := (self prefixPatterns , #( '(a)|(b)' '((a)|(b))+' 'x*' '(x)*y' '()' '(a)' 'a(b)?c' '\bfoo\b' '^ab' 'ab$' '\<w' 'q\>' '[a-c]+d' '(?=a)a.' '(?!ab)a.' 'a.*b' '(ab|a)(bc|c)' '(a|b)*c' '.' '' )) select: [ :each | self isRegex: each ].
	apis := {
		        (#searchStream: -> [ :matcher :stream | matcher searchStream: stream ]).
		        (#matchesStream: -> [ :matcher :stream | matcher matchesStream: stream ]).
		        (#matchesStreamPrefix: -> [ :matcher :stream | matcher matchesStreamPrefix: stream ]).
		        (#matchesOnStream:do: -> [ :matcher :stream |
		         | matches |
		         matches := OrderedCollection new.
		         matcher matchesOnStream: stream do: [ :each | matches add: each ].
		         matches asArray ]).
		        (#copyStream:to:replacingMatchesWith: -> [ :matcher :stream |
		         | out |
		         out := WriteStream on: String new.
		         matcher copyStream: stream to: out replacingMatchesWith: '<>'.
		         out contents ]).
		        (#copyStream:to:translatingMatchesUsing: -> [ :matcher :stream |
		         | out |
		         out := WriteStream on: String new.
		         matcher copyStream: stream to: out translatingMatchesUsing: [ :each | each reversed ].
		         out contents ]) }.
	#( false true ) do: [ :ignoreCase |
		patterns do: [ :pattern |
			texts do: [ :text |
				apis do: [ :api |
					| run pharo fast |
					run := [
					       | matcher stream answer |
					       matcher := RxMatcher forString: pattern ignoreCase: ignoreCase.
					       stream := VMPrimitiveOverridesLogStream on: text.
					       answer := self attempt: [ api value value: matcher value: stream ].
					       {
						       answer.
						       stream position.
						       (stream log reject: [ :each | each == #position ]) asArray } ].
					pharo := self pharo: run.
					fast := run value.
					self
						assert: fast = pharo
						description: [ 'regex ' , pattern printString , ' ignoreCase ' , ignoreCase printString , ' on ' , text printString , ' by ' , api key , ': ' , fast printString , ' instead of ' , pharo printString ] ] ] ] ]
]

{ #category : 'tests' }
VMPrimitiveOverridesRegexTest >> testPrefixMapSwitch [
	"Building a matcher and matching (matches:, matchesPrefix:, matchesRegex:) run Pharo's code only: RxMatchOptimizer>>#prefixTester is Pharo's, and its block stays in the optimizer. A search (search:, copy:replacingMatchesWith:) puts the block of usePrefixMap in its place only after 16 positions with more to try (none on a text of 16 characters), also for a matcher built with Pharo's code, and not while VMPrimitiveOverrides hidden; a second search keeps it. When a prefix is not a Character below 256, that block is Pharo's: the same bytecodes"

	| short long |
	self assert: (RxMatchOptimizer >> #prefixTester) package name equals: 'Regex-Core'.
	short := String new: 16 withAll: $~.
	long := String new: 17 withAll: $~.
	#( false true ) do: [ :ignoreCase |
		self prefixPatterns do: [ :pattern |
			| characters block matcher optimizer mappable |
			characters := (RxMatchOptimizer new initialize: (RxParser new parse: pattern) ignoreCase: ignoreCase) instVarNamed: 'prefixes'.
			ignoreCase ifTrue: [ characters := characters collect: [ :each | each asUppercase ] ].
			mappable := characters allSatisfy: [ :each | each asInteger < 256 ].
			#( #matches: #matchesPrefix: #search: #copy: #copyHidden #searchHidden ) do: [ :use |
				matcher := RxMatcher forString: pattern ignoreCase: ignoreCase.
				optimizer := matcher instVarNamed: 'startOptimizer'.
				block := optimizer instVarNamed: 'testBlock'.
				self assert: block method selector equals: #prefixTester.
				use = #copyHidden ifTrue: [ self pharo: [ matcher copy: long , long replacingMatchesWith: '' ] ].
				use = #searchHidden ifTrue: [ self pharo: [ matcher search: long , long ] ].
				(#( #matches: #matchesPrefix: ) includes: use) ifTrue: [ matcher perform: use with: long , long ].
				use = #search: ifTrue: [ matcher search: short ].
				use = #copy: ifTrue: [ matcher copy: short replacingMatchesWith: '' ].
				self assert: (optimizer instVarNamed: 'testBlock') == block description: [ pattern , ' ' , use , ' replaced the block of Pharo''s prefixTester' ] ].
			#( #search: #copy:replacingMatchesWith: #built ) do: [ :use |
				| swapped |
				use = #built
					ifTrue: [
						matcher := self pharo: [ RxMatcher forString: pattern ignoreCase: ignoreCase ].
						matcher search: long ]
					ifFalse: [
						matcher := RxMatcher forString: pattern ignoreCase: ignoreCase.
						use = #search:
							ifTrue: [ matcher search: long ]
							ifFalse: [ matcher copy: long replacingMatchesWith: '' ] ].
				optimizer := matcher instVarNamed: 'startOptimizer'.
				swapped := optimizer instVarNamed: 'testBlock'.
				self
					assert: swapped method selector
					equals: (mappable ifTrue: [ #prefixMapTesterOn:map: ] ifFalse: [ #prefixLookupTesterOn: ]).
				mappable ifFalse: [
					block := (RxMatchOptimizer new initialize: (RxParser new parse: pattern) ignoreCase: ignoreCase) instVarNamed: 'testBlock'.
					self
						assert: swapped compiledBlock bytecodes equals: block compiledBlock bytecodes;
						assert: swapped numCopiedValues equals: block numCopiedValues ].
				matcher search: long , long.
				optimizer usePrefixMap.
				self assert: (optimizer instVarNamed: 'testBlock') identicalTo: swapped ] ] ]
]

{ #category : 'tests' }
VMPrimitiveOverridesRegexTest >> testPrefixTester [
	"The block that RxMatchOptimizer>>#usePrefixMap puts in place of the block of Pharo's prefixTester answers what Pharo's block answers, or the same error, for every probe"

	#( false true ) do: [ :ignoreCase |
		self prefixPatterns do: [ :pattern |
			| optimizer pharo fast |
			optimizer := RxMatchOptimizer new initialize: (RxParser new parse: pattern) ignoreCase: ignoreCase.
			pharo := optimizer instVarNamed: 'testBlock'.
			optimizer usePrefixMap.
			fast := optimizer instVarNamed: 'testBlock'.
			self deny: fast identicalTo: pharo.
			self prefixProbes do: [ :probe |
				self
					assert: (self attempt: [ fast value: probe value: nil ])
					equals: (self attempt: [ pharo value: probe value: nil ]) ] ] ]
]

{ #category : 'tests' }
VMPrimitiveOverridesRegexTest >> testRepeatedGroups [
	"A group repeated over a long text (each repetition adds the positions of the markers of the group) takes no longer than with Pharo's code: the overrides move the OrderedCollections of the markers (RxMatcher>>#takeMarkers) instead of copying their positions, which would take a time quadratic in the length of the text"

	| random text |
	random := Random seed: 7.
	text := (String new: 960) collect: [ :each | 'ab' atRandom: random ].
	#( '((a)|(b))+' '(a|b)+' '([ab])*' '((a|b))*' ) do: [ :pattern |
		self assert: (pattern asRegex matches: text) equals: (self pharo: [ pattern asRegex matches: text ]).
		self assertTimeOf: [ pattern asRegex matches: text ] atMost: 1 ]
]

{ #category : 'tests' }
VMPrimitiveOverridesRegexTest >> testRandomPatterns [
	"Random regexes on random strings and on texts of the image"

	| random texts |
	random := Random seed: 20261128.
	texts := self imageTexts first: 3.
	1 to: 600 do: [ :index |
		| pattern strings |
		pattern := (self randomPattern: random depth: 2) first.
		strings := (1 to: 8) collect: [ :i | self randomString: random ].
		(self isRegex: pattern) ifTrue: [
			self assertSame: pattern on: strings.
			index \\ 20 = 0 ifTrue: [ self assertSame: pattern on: texts ] ] ]
]

{ #category : 'helpers' }
VMPrimitiveOverridesRegexTest >> withoutDebugIds: aString [
	"aString without the digits after each #debugId: (MicRootBlock numbers the documents it parses)"

	| key index stream |
	key := '#debugId:'.
	stream := String new writeStream.
	index := 1.
	[
	| found |
	found := aString indexOfSubCollection: key startingAt: index.
	found = 0 ] whileFalse: [
		| found |
		found := aString indexOfSubCollection: key startingAt: index.
		stream nextPutAll: (aString copyFrom: index to: found + key size - 1).
		index := found + key size.
		[ index <= aString size and: [ (aString at: index) isDigit ] ] whileTrue: [ index := index + 1 ] ].
	stream nextPutAll: (aString copyFrom: index to: aString size).
	^ stream contents
]

{ #category : 'data' }
VMPrimitiveOverridesRegexTest >> wideAtoms [
	"Atoms of the random regexes made of wideCharacters: alone, as several prefixes of a search, and in a class"

	| e y |
	e := String with: self wideCharacters first.
	y := String with: (self wideCharacters at: 2).
	^ { e. y. ('(' , e , '|' , y , ')'). ('[' , self wideCharacters , ']') }
]

{ #category : 'data' }
VMPrimitiveOverridesRegexTest >> wideCharacters [
	"e with an acute accent (233), y with a diaeresis (255, whose upper case is 376), A with a macron (256), alpha (945): around the map of 256 characters of RxMatchOptimizer>>#usePrefixMap"

	^ String withAll: ({ 233. 255. 256. 945 } collect: [ :each | Character value: each ])
]
