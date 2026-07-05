package openfl.display3D._internal;

/**
 * Based on GLSL ES 1.0 Spec
 * https://www.khronos.org/files/opengles_shading_language.pdf
 *
 * @author George Corney (https://github.com/haxiomic/haxe-glsl-parser)
 *
 * Single pass scanner, each token is recognized from its first characters and then read to its end
 */
@:noDebug
class GLSLTokenizer
{
	static public var warnings:Array<String>;
	@:noCompletion
	static public var verbose:Bool = false;

	static public function tokenize(source:String, ?onWarn:String->Void, ?onError:String->Void, ignoreSkippable:Bool = false):Array<Token>
	{
		warnings = [];

		final tokens:Array<Token> = [];
		final length = source.length;

		var i = 0; // pos
		var line = 1; // line & col
		var col = 1;
		var previous:TokenType = null; // skipped tokens

		while (i < length)
		{
			final start = i;
			final ch = StringTools.fastCodeAt(source, i);
			final next = codeAt(source, i + 1, length);

			var type:TokenType = null;
			var multiline = false;

			// check for comments
			if (ch == "/".code && next == "*".code)
			{
				i++;
				while (i + 1 < length
					&& !(StringTools.fastCodeAt(source, i) == "*".code && StringTools.fastCodeAt(source, i + 1) == "/".code))
					i++;

				if (i + 1 >= length)
				{
					for (j in start...length)
					{
						if (StringTools.fastCodeAt(source, j) == "\n".code)
						{
							line++;
							col = 1;
						}
						else
						{
							col++;
						}
					}

					error('unclosed mode BLOCK_COMMENT', line, col, onError);
					break;
				}

				i += 2;
				type = BLOCK_COMMENT;
				multiline = true;
			}
			else if (ch == "/".code && next == "/".code)
			{
				i += 2;
				while (i < length && StringTools.fastCodeAt(source, i) != "\n".code)
					i++;

				type = LINE_COMMENT;
			}
			else if (ch == "#".code && isLineStart(source, i))
			{
				i++;
				while (i < length
					&& !(StringTools.fastCodeAt(source, i) == "\n".code && StringTools.fastCodeAt(source, i - 1) != "\\".code))
					i++;

				type = PREPROCESSOR_DIRECTIVE;
				multiline = true;
			}
			else if (isSpace(ch))
			{
				// ignore whitespace
				i++;
				while (i < length && isSpace(StringTools.fastCodeAt(source, i)))
					i++;

				type = WHITESPACE;
				multiline = true;
			}
			else if (isAlpha(ch))
			{
				i++;
				while (i < length && isAlphaNum(StringTools.fastCodeAt(source, i)))
					i++;
			}
			else
			{
				i = floatEnd(source, i, length);

				if (i != start)
				{
					type = FLOATCONSTANT;
				}
				else if (isOperator(ch))
				{
					i += operatorLength(ch, next, codeAt(source, i + 2, length));
				}
				else if (ch == "0".code && (next == "x".code || next == "X".code) && isHex(codeAt(source, i + 2, length)))
				{
					i += 3;
					while (i < length && isHex(StringTools.fastCodeAt(source, i)))
						i++;

					type = INTCONSTANT;
				}
				else if (ch == "0".code && isOctal(next))
				{
					i += 2;
					while (i < length && isOctal(StringTools.fastCodeAt(source, i)))
						i++;

					type = INTCONSTANT;
				}
				else if (isDigit(ch))
				{
					i++;
					while (i < length && isDigit(StringTools.fastCodeAt(source, i)))
						i++;

					type = INTCONSTANT;
				}
				else
				{
					warn('unrecognized token ' + source.charAt(i), line, col, onWarn);

					i++;
					col++;
					continue;
				}
			}

			final lineStart = line;
			final colStart = col;

			if (multiline)
			{
				for (j in start...i)
				{
					if (StringTools.fastCodeAt(source, j) == "\n".code)
					{
						line++;
						col = 1;
					}
					else
					{
						col++;
					}
				}
			}
			else
			{
				col += i - start;
			}

			if (ignoreSkippable && (type == WHITESPACE || type == BLOCK_COMMENT || type == LINE_COMMENT))
			{
				previous = type;
				continue;
			}

			final data = source.substring(start, i);

			if (type == null)
			{
				if (isAlpha(ch))
				{
					// in order of priority
					// check if it's a keyword
					type = keywordMap.get(data);
					// check if it's a field selection
					if (type == null && previous == DOT) type = FIELD_SELECTION;
					// otherwise it must be an identifier
					if (type == null) type = IDENTIFIER;
					// it may be a TYPE_NAME, but this is handled in a later pass
				}
				else
				{
					type = operatorMap.get(data);
				}
			}

			if (verbose) trace('building token $type ($data)');

			tokens.push(new Token(type, data, start, lineStart, colStart));
			previous = type;

			if (type == RESERVED_KEYWORD) warn('using reserved keyword $data', line, col, onWarn);
		}

		return tokens;
	}

	// Error Reporting
	static function warn(msg:String, line:Int, col:Int, onWarn:String->Void)
	{
		if (onWarn != null) onWarn(msg);
		else
			warnings.push('Tokenizer Warning: $msg, line $line, column $col');
	}

	static function error(msg:String, line:Int, col:Int, onError:String->Void)
	{
		if (onError != null) onError(msg);
		else
			throw 'Tokenizer Error: $msg, line $line, column $col';
	}

	// helpers
	static inline function codeAt(source:String, j:Int, length:Int):Int
		return j < length ? StringTools.fastCodeAt(source, j) : -1;

	static inline function isSpace(ch:Int):Bool
		return ch == 32 || ch == 9 || ch == 10 || ch == 13 || ch == 11 || ch == 12;

	static inline function isDigit(ch:Int):Bool
		return ch >= "0".code && ch <= "9".code;

	static inline function isOctal(ch:Int):Bool
		return ch >= "0".code && ch <= "7".code;

	static inline function isHex(ch:Int):Bool
		return (ch >= "0".code && ch <= "9".code) || (ch >= "a".code && ch <= "f".code) || (ch >= "A".code && ch <= "F".code);

	static inline function isAlpha(ch:Int):Bool
		return (ch >= "a".code && ch <= "z".code) || (ch >= "A".code && ch <= "Z".code) || ch == "_".code;

	static inline function isAlphaNum(ch:Int):Bool
		return isAlpha(ch) || isDigit(ch);

	static inline function isOperator(ch:Int):Bool
	{
		return switch (ch)
		{
			case "&".code, "<".code, "=".code, ">".code, "|".code, "*".code, "?".code, "!".code, "+".code, "%".code, "(".code, ")".code, "{".code, "}".code,
				".".code, "~".code, ":".code, ",".code, ";".code, "/".code, "-".code, "^".code, "[".code, "]".code:
				true;
			default:
				false;
		}
	}

	// a preprocessor directives # can only be proceeded with whitespace within its line
	static function isLineStart(source:String, i:Int):Bool
	{
		var j = i - 1;

		while (j >= 0)
		{
			final ch = StringTools.fastCodeAt(source, j);
			if (ch == "\n".code) break;
			if (!isSpace(ch)) return false; // non-whitespace character found between # and line start
			j--;
		}

		return true;
	}

	static function operatorLength(ch:Int, next:Int, afterNext:Int):Int
	{
		final assign = next == "=".code;
		final twice = next == ch;

		return switch (ch)
		{
			case "<".code, ">".code:
				twice ? (afterNext == "=".code ? 3 : 2) : (assign ? 2 : 1);
			case "+".code, "-".code, "&".code, "|".code, "^".code:
				(twice || assign) ? 2 : 1;
			case "=".code, "!".code, "*".code, "/".code, "%".code:
				assign ? 2 : 1;
			default:
				1;
		}
	}

	static function floatEnd(source:String, i:Int, length:Int):Int
	{
		var j = i;
		while (j < length && isDigit(StringTools.fastCodeAt(source, j)))
			j++;

		var fractional = false;

		if (j > i && codeAt(source, j, length) == ".".code)
		{
			j++;
			fractional = true;
		}
		else if (j == i && codeAt(source, i, length) == ".".code && isDigit(codeAt(source, i + 1, length)))
		{
			j = i + 2;
			fractional = true;
		}

		if (fractional)
		{
			while (j < length && isDigit(StringTools.fastCodeAt(source, j)))
				j++;
		}
		else if (j == i)
		{
			return i;
		}

		final exponent = codeAt(source, j, length);

		if (exponent == "e".code || exponent == "E".code)
		{
			final sign = codeAt(source, j + 1, length);
			final signed = sign == "+".code || sign == "-".code;

			if (isDigit(codeAt(source, signed ? j + 2 : j + 1, length)))
			{
				j += signed ? 3 : 2;
				while (j < length && isDigit(StringTools.fastCodeAt(source, j)))
					j++;

				return j;
			}
		}

		return fractional ? j : i;
	}

	static var operatorMap:Map<String, TokenType> = [
		'<<' => LEFT_OP,
		'>>' => RIGHT_OP,
		'++' => INC_OP,
		'--' => DEC_OP,
		'<=' => LE_OP,
		'>=' => GE_OP,
		'==' => EQ_OP,
		'!=' => NE_OP,
		'&&' => AND_OP,
		'||' => OR_OP,
		'^^' => XOR_OP,
		'*=' => MUL_ASSIGN,
		'/=' => DIV_ASSIGN,
		'+=' => ADD_ASSIGN,
		'%=' => MOD_ASSIGN,
		'-=' => SUB_ASSIGN,
		'<<=' => LEFT_ASSIGN,
		'>>=' => RIGHT_ASSIGN,
		'&=' => AND_ASSIGN,
		'^=' => XOR_ASSIGN,
		'|=' => OR_ASSIGN,
		'(' => LEFT_PAREN,
		')' => RIGHT_PAREN,
		'[' => LEFT_BRACKET,
		']' => RIGHT_BRACKET,
		'{' => LEFT_BRACE,
		'}' => RIGHT_BRACE,
		'.' => DOT,
		',' => COMMA,
		':' => COLON,
		'=' => EQUAL,
		';' => SEMICOLON,
		'!' => BANG,
		'-' => DASH,
		'~' => TILDE,
		'+' => PLUS,
		'*' => STAR,
		'/' => SLASH,
		'%' => PERCENT,
		'<' => LEFT_ANGLE,
		'>' => RIGHT_ANGLE,
		'|' => VERTICAL_BAR,
		'^' => CARET,
		'&' => AMPERSAND,
		'?' => QUESTION
	];
	static var keywordMap:Map<String, TokenType> = [
		'attribute' => ATTRIBUTE,
		'uniform' => UNIFORM,
		'varying' => VARYING,
		'const' => CONST,
		'void' => VOID,
		'int' => INT,
		'float' => FLOAT,
		'bool' => BOOL,
		'vec2' => VEC2,
		'vec3' => VEC3,
		'vec4' => VEC4,
		'bvec2' => BVEC2,
		'bvec3' => BVEC3,
		'bvec4' => BVEC4,
		'ivec2' => IVEC2,
		'ivec3' => IVEC3,
		'ivec4' => IVEC4,
		'mat2' => MAT2,
		'mat3' => MAT3,
		'mat4' => MAT4,
		'sampler2D' => SAMPLER2D,
		'samplerCube' => SAMPLERCUBE,
		'break' => BREAK,
		'continue' => CONTINUE,
		'while' => WHILE,
		'do' => DO,
		'for' => FOR,
		'if' => IF,
		'else' => ELSE,
		'return' => RETURN,
		'discard' => DISCARD,
		'struct' => STRUCT,
		'in' => IN,
		'out' => OUT,
		'inout' => INOUT,
		'invariant' => INVARIANT,
		'precision' => PRECISION,
		'highp' => HIGH_PRECISION,
		'mediump' => MEDIUM_PRECISION,
		'lowp' => LOW_PRECISION,
		'true' => BOOLCONSTANT,
		'false' => BOOLCONSTANT,
		// future
		'asm' => RESERVED_KEYWORD,
		'class' => RESERVED_KEYWORD,
		'union' => RESERVED_KEYWORD,
		'enum' => RESERVED_KEYWORD,
		'typedef' => RESERVED_KEYWORD,
		'template' => RESERVED_KEYWORD,
		'this' => RESERVED_KEYWORD,
		'packed' => RESERVED_KEYWORD,
		'goto' => RESERVED_KEYWORD,
		'switch' => RESERVED_KEYWORD,
		'default' => RESERVED_KEYWORD,
		'inline' => RESERVED_KEYWORD,
		'noinline' => RESERVED_KEYWORD,
		'volatile' => RESERVED_KEYWORD,
		'public' => RESERVED_KEYWORD,
		'static' => RESERVED_KEYWORD,
		'extern' => RESERVED_KEYWORD,
		'external' => RESERVED_KEYWORD,
		'interface' => RESERVED_KEYWORD,
		'long' => RESERVED_KEYWORD,
		'short' => RESERVED_KEYWORD,
		'double' => RESERVED_KEYWORD,
		'half' => RESERVED_KEYWORD,
		'fixed' => RESERVED_KEYWORD,
		'unsigned' => RESERVED_KEYWORD,
		'input' => RESERVED_KEYWORD,
		'output' => RESERVED_KEYWORD,
		'hvec2' => RESERVED_KEYWORD,
		'hvec3' => RESERVED_KEYWORD,
		'hvec4' => RESERVED_KEYWORD,
		'dvec2' => RESERVED_KEYWORD,
		'dvec3' => RESERVED_KEYWORD,
		'dvec4' => RESERVED_KEYWORD,
		'fvec2' => RESERVED_KEYWORD,
		'fvec3' => RESERVED_KEYWORD,
		'fvec4' => RESERVED_KEYWORD,
		'sampler1DShadow' => RESERVED_KEYWORD,
		'sampler2DShadow' => RESERVED_KEYWORD,
		'sampler2DRect' => RESERVED_KEYWORD,
		'sampler3DRect' => RESERVED_KEYWORD,
		'sampler2DRectShadow' => RESERVED_KEYWORD,
		'sizeof' => RESERVED_KEYWORD,
		'cast' => RESERVED_KEYWORD,
		'namespace' => RESERVED_KEYWORD,
		'using' => RESERVED_KEYWORD
	];

	static public var skippableTypes(default, null):Array<TokenType> = [WHITESPACE, BLOCK_COMMENT, LINE_COMMENT];
}

@:noDebug
final class Token
{
	public var type:TokenType;
	public var data:String;
	public var position:Int;
	public var line:Int;
	public var column:Int;

	public function new(type:TokenType, data:String, position:Int, line:Int, column:Int)
	{
		this.type = type;
		this.data = data;
		this.position = position;
		this.line = line;
		this.column = column;
	}
}

enum TokenType
{
	// keywords
	ATTRIBUTE;
	CONST;
	BOOL;
	FLOAT;
	INT;
	BREAK;
	CONTINUE;
	DO;
	ELSE;
	FOR;
	IF;
	DISCARD;
	RETURN;
	BVEC2;
	BVEC3;
	BVEC4;
	IVEC2;
	IVEC3;
	IVEC4;
	VEC2;
	VEC3;
	VEC4;
	MAT2;
	MAT3;
	MAT4;
	IN;
	OUT;
	INOUT;
	UNIFORM;
	VARYING;
	SAMPLER2D;
	SAMPLERCUBE;
	STRUCT;
	VOID;
	WHILE;

	INVARIANT;
	HIGH_PRECISION;
	MEDIUM_PRECISION;
	LOW_PRECISION;
	PRECISION;

	BOOLCONSTANT;

	// identifier
	IDENTIFIER;
	TYPE_NAME;
	FIELD_SELECTION;

	// operators
	LEFT_OP;
	RIGHT_OP;
	INC_OP;
	DEC_OP;
	LE_OP;
	GE_OP;
	EQ_OP;
	NE_OP;
	AND_OP;
	OR_OP;
	XOR_OP;
	MUL_ASSIGN;
	DIV_ASSIGN;
	ADD_ASSIGN;
	MOD_ASSIGN;
	SUB_ASSIGN;
	LEFT_ASSIGN;
	RIGHT_ASSIGN;
	AND_ASSIGN;
	XOR_ASSIGN;
	OR_ASSIGN;
	LEFT_PAREN;
	RIGHT_PAREN;
	LEFT_BRACKET;
	RIGHT_BRACKET;
	LEFT_BRACE;
	RIGHT_BRACE;
	DOT;
	COMMA;
	COLON;
	EQUAL;
	SEMICOLON;
	BANG;
	DASH;
	TILDE;
	PLUS;
	STAR;
	SLASH;
	PERCENT;
	LEFT_ANGLE;
	RIGHT_ANGLE;
	VERTICAL_BAR;
	CARET;
	AMPERSAND;
	QUESTION;

	// integer-constant
	INTCONSTANT;

	// floating-constant
	FLOATCONSTANT;

	// other
	WHITESPACE; // (non-spec)
	BLOCK_COMMENT; // (non-spec)
	LINE_COMMENT; // (non-spec)
	PREPROCESSOR_DIRECTIVE; // (non-spec)
	RESERVED_KEYWORD; // (non-spec)
}
