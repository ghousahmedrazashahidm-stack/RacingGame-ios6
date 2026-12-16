#import "GameView.h"
#import <QuartzCore/QuartzCore.h>

#define NUM_GEARS 5

@implementation GameView {
    CADisplayLink *_link;
    CFTimeInterval _last;

    // state
    float _speed;        // km/h
    int   _gear;         // 1..5
    float _carX;         // offset from road center (points)
    float _steer;        // smoothed -1..1
    float _roadScroll;
    float _distance;     // meters
    int   _colorIdx;
    int   _carType;      // 0 sedan, 1 sports, 2 truck

    // inputs
    BOOL _gas, _brake, _left, _right;

    NSArray *_colors;
    NSArray *_colorNames;
    NSArray *_carNames;
    UIView *_hud;
}

#pragma mark - setup

- (id)initWithFrame:(CGRect)frame {
    if ((self = [super initWithFrame:frame])) {
        self.backgroundColor = [UIColor blackColor];
        self.multipleTouchEnabled = YES;
        self.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        _gear = 1;
        _colors = @[[UIColor redColor], [UIColor colorWithRed:0.1 green:0.4 blue:1 alpha:1],
                    [UIColor yellowColor], [UIColor colorWithRed:0.1 green:0.75 blue:0.2 alpha:1],
                    [UIColor orangeColor], [UIColor purpleColor], [UIColor whiteColor],
                    [UIColor colorWithWhite:0.15 alpha:1]];
        _colorNames = @[@"Red", @"Blue", @"Yellow", @"Green", @"Orange", @"Purple", @"White", @"Black"];
        _carNames = @[@"Sedan", @"Sports", @"Truck"];
        [self buildControls];
        _link = [CADisplayLink displayLinkWithTarget:self selector:@selector(tick:)];
        [_link addToRunLoop:[NSRunLoop mainRunLoop] forMode:NSRunLoopCommonModes];
    }
    return self;
}

- (UIButton *)buttonWithTitle:(NSString *)t frame:(CGRect)f mask:(UIViewAutoresizing)m {
    UIButton *b = [UIButton buttonWithType:UIButtonTypeCustom];
    b.frame = f;
    b.autoresizingMask = m;
    [b setTitle:t forState:UIControlStateNormal];
    b.titleLabel.font = [UIFont boldSystemFontOfSize:22];
    b.titleLabel.numberOfLines = 2;
    b.titleLabel.textAlignment = NSTextAlignmentCenter;
    [b setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    b.backgroundColor = [UIColor colorWithWhite:0.2 alpha:0.75];
    b.layer.cornerRadius = 14;
    b.layer.borderWidth = 2;
    b.layer.borderColor = [UIColor colorWithWhite:1 alpha:0.6].CGColor;
    [self addSubview:b];
    return b;
}

- (void)hold:(UIButton *)b down:(SEL)d {
    [b addTarget:self action:d forControlEvents:UIControlEventTouchDown];
    SEL up = NSSelectorFromString([NSStringFromSelector(d) stringByReplacingOccurrencesOfString:@"Down" withString:@"Up"]);
    [b addTarget:self action:up forControlEvents:UIControlEventTouchUpInside | UIControlEventTouchUpOutside | UIControlEventTouchCancel | UIControlEventTouchDragExit];
}

- (void)buildControls {
    UIViewAutoresizing BL = UIViewAutoresizingFlexibleTopMargin | UIViewAutoresizingFlexibleRightMargin;
    UIViewAutoresizing BR = UIViewAutoresizingFlexibleTopMargin | UIViewAutoresizingFlexibleLeftMargin;
    UIViewAutoresizing TR = UIViewAutoresizingFlexibleBottomMargin | UIViewAutoresizingFlexibleLeftMargin;
    CGFloat W = self.bounds.size.width, H = self.bounds.size.height;

    // steering (bottom left)
    UIButton *l = [self buttonWithTitle:@"◀" frame:CGRectMake(20, H - 150, 120, 120) mask:BL];
    UIButton *r = [self buttonWithTitle:@"▶" frame:CGRectMake(160, H - 150, 120, 120) mask:BL];
    l.titleLabel.font = r.titleLabel.font = [UIFont boldSystemFontOfSize:48];
    [self hold:l down:@selector(leftDown)];
    [self hold:r down:@selector(rightDown)];

    // gas / brake (bottom right)
    UIButton *gas = [self buttonWithTitle:@"GAS" frame:CGRectMake(W - 150, H - 150, 130, 120) mask:BR];
    UIButton *brk = [self buttonWithTitle:@"BRAKE" frame:CGRectMake(W - 300, H - 150, 130, 120) mask:BR];
    gas.backgroundColor = [UIColor colorWithRed:0 green:0.5 blue:0 alpha:0.8];
    brk.backgroundColor = [UIColor colorWithRed:0.6 green:0 blue:0 alpha:0.8];
    [self hold:gas down:@selector(gasDown)];
    [self hold:brk down:@selector(brakeDown)];

    // gears (right, above pedals)
    UIButton *gu = [self buttonWithTitle:@"GEAR\n▲" frame:CGRectMake(W - 150, H - 290, 130, 110) mask:BR];
    UIButton *gd = [self buttonWithTitle:@"GEAR\n▼" frame:CGRectMake(W - 300, H - 290, 130, 110) mask:BR];
    [gu addTarget:self action:@selector(gearUp) forControlEvents:UIControlEventTouchDown];
    [gd addTarget:self action:@selector(gearDown) forControlEvents:UIControlEventTouchDown];

    // car & color (top right)
    UIButton *col = [self buttonWithTitle:@"COLOR" frame:CGRectMake(W - 150, 20, 130, 70) mask:TR];
    UIButton *car = [self buttonWithTitle:@"CAR" frame:CGRectMake(W - 300, 20, 130, 70) mask:TR];
    [col addTarget:self action:@selector(nextColor) forControlEvents:UIControlEventTouchUpInside];
    [car addTarget:self action:@selector(nextCar) forControlEvents:UIControlEventTouchUpInside];
}

#pragma mark - input actions

- (void)gasDown   { _gas = YES; }   - (void)gasUp   { _gas = NO; }
- (void)brakeDown { _brake = YES; } - (void)brakeUp { _brake = NO; }
- (void)leftDown  { _left = YES; }  - (void)leftUp  { _left = NO; }
- (void)rightDown { _right = YES; } - (void)rightUp { _right = NO; }
- (void)gearUp    { if (_gear < NUM_GEARS) _gear++; }
- (void)gearDown  { if (_gear > 1) _gear--; }
- (void)nextColor { _colorIdx = (_colorIdx + 1) % _colors.count; }
- (void)nextCar   { _carType = (_carType + 1) % 3; }

#pragma mark - simulation

- (float)gearMax { return 45.0f * _gear * (_carType == 1 ? 1.15f : (_carType == 2 ? 0.85f : 1.0f)); }
- (float)accel   { return _carType == 1 ? 70 : (_carType == 2 ? 45 : 55); }
- (float)handling{ return _carType == 1 ? 1.25f : (_carType == 2 ? 0.8f : 1.0f); }

- (void)tick:(CADisplayLink *)link {
    CFTimeInterval now = link.timestamp;
    float dt = _last ? (float)(now - _last) : 1.0f / 60.0f;
    _last = now;
    if (dt > 0.05f) dt = 0.05f;

    float roadW = 380, half = roadW / 2;
    float gm = [self gearMax];
    float rpm = _speed / gm;                         // 0..1+
    float torque = (rpm < 0.15f) ? 0.5f + rpm * 3.3f : 1.0f; // weak at very low rpm in high gear

    if (_brake) {
        _speed -= 130 * dt;
    } else if (_gas) {
        if (_speed < gm) _speed += [self accel] * (1.0f - rpm * 0.7f) * torque * dt;
        else _speed -= 40 * dt;                      // engine braking if above gear limit
    } else {
        _speed -= (_speed > gm ? 40 : 14) * dt;      // coasting
    }

    // off-road drag
    BOOL off = fabsf(_carX) > half - 20;
    if (off && _speed > 50) _speed -= 90 * dt;
    if (_speed < 0) _speed = 0;

    // steering
    float target = (_left ? -1 : 0) + (_right ? 1 : 0);
    _steer += (target - _steer) * MIN(1.0f, dt * 8);
    float grip = MIN(1.0f, _speed / 25.0f);          // can't steer when stopped
    _carX += _steer * grip * 220 * [self handling] * dt;
    float lim = half + 90;
    if (_carX > lim) { _carX = lim; _speed *= 0.97f; }
    if (_carX < -lim) { _carX = -lim; _speed *= 0.97f; }

    float mps = _speed / 3.6f;
    _roadScroll += mps * 8 * dt;                     // px scroll
    _distance += mps * dt;

    [self setNeedsDisplay];
}

#pragma mark - drawing

- (void)drawRect:(CGRect)rect {
    CGContextRef c = UIGraphicsGetCurrentContext();
    CGFloat W = self.bounds.size.width, H = self.bounds.size.height;
    CGFloat cx = W / 2, roadW = 380, half = roadW / 2;

    // grass
    CGContextSetRGBFillColor(c, 0.12, 0.5, 0.15, 1);
    CGContextFillRect(c, self.bounds);
    // grass stripes
    CGFloat sh = 120;
    CGContextSetRGBFillColor(c, 0.1, 0.45, 0.13, 1);
    for (int i = -1; i < H / sh + 2; i++) {
        CGFloat y = fmodf(_roadScroll, sh * 2) + i * sh * 2;
        CGContextFillRect(c, CGRectMake(0, y, W, sh));
    }

    // road
    CGContextSetRGBFillColor(c, 0.25, 0.25, 0.27, 1);
    CGContextFillRect(c, CGRectMake(cx - half, 0, roadW, H));
    // edge lines
    CGContextSetRGBFillColor(c, 1, 1, 1, 1);
    CGContextFillRect(c, CGRectMake(cx - half, 0, 8, H));
    CGContextFillRect(c, CGRectMake(cx + half - 8, 0, 8, H));
    // rumble strips
    CGFloat seg = 40;
    for (int i = -1; i < H / seg + 2; i++) {
        CGFloat y = fmodf(_roadScroll, seg * 2) + i * seg * 2;
        CGContextSetRGBFillColor(c, 0.9, 0.1, 0.1, 1);
        CGContextFillRect(c, CGRectMake(cx - half - 10, y, 10, seg));
        CGContextFillRect(c, CGRectMake(cx + half, y, 10, seg));
    }
    // center dashes (two lanes)
    CGContextSetRGBFillColor(c, 1, 1, 0.8, 1);
    CGFloat dash = 70, gap = 70;
    CGFloat period = dash + gap;
    for (int i = -1; i < H / period + 2; i++) {
        CGFloat y = fmodf(_roadScroll, period) + i * period;
        CGContextFillRect(c, CGRectMake(cx - 4, y, 8, dash));
    }

    // trees
    CGFloat tp = 200;
    for (int i = -1; i < H / tp + 2; i++) {
        CGFloat y = fmodf(_roadScroll, tp) + i * tp;
        [self drawTreeAt:CGPointMake(cx - half - 90 - (i & 1) * 40, y) in:c];
        [self drawTreeAt:CGPointMake(cx + half + 90 + ((i + 1) & 1) * 40, y + 90) in:c];
    }

    // car
    [self drawCarAt:CGPointMake(cx + _carX, H - 220) in:c];

    [self drawHUD:c size:CGSizeMake(W, H)];
}

- (void)drawTreeAt:(CGPoint)p in:(CGContextRef)c {
    CGContextSetRGBFillColor(c, 0.35, 0.2, 0.08, 1);
    CGContextFillRect(c, CGRectMake(p.x - 4, p.y - 4, 8, 8));
    CGContextSetRGBFillColor(c, 0.05, 0.32, 0.08, 1);
    CGContextFillEllipseInRect(c, CGRectMake(p.x - 28, p.y - 28, 56, 56));
    CGContextSetRGBFillColor(c, 0.1, 0.4, 0.12, 1);
    CGContextFillEllipseInRect(c, CGRectMake(p.x - 18, p.y - 22, 36, 36));
}

- (void)drawCarAt:(CGPoint)p in:(CGContextRef)c {
    CGFloat w, h;
    switch (_carType) { case 1: w = 62; h = 140; break; case 2: w = 74; h = 170; break; default: w = 68; h = 150; }
    UIColor *body = _colors[_colorIdx];

    CGContextSaveGState(c);
    CGContextTranslateCTM(c, p.x, p.y);
    CGContextRotateCTM(c, _steer * 0.18f);           // lean into the turn

    // shadow
    CGContextSetRGBFillColor(c, 0, 0, 0, 0.3);
    CGContextFillEllipseInRect(c, CGRectMake(-w / 2 - 6, -h / 2 + 8, w + 12, h));

    // wheels
    CGContextSetRGBFillColor(c, 0.05, 0.05, 0.05, 1);
    CGFloat ww = 14, wh = 34;
    CGContextFillRect(c, CGRectMake(-w / 2 - 6, -h / 2 + 18, ww, wh));
    CGContextFillRect(c, CGRectMake(w / 2 - 8, -h / 2 + 18, ww, wh));
    CGContextFillRect(c, CGRectMake(-w / 2 - 6, h / 2 - 52, ww, wh));
    CGContextFillRect(c, CGRectMake(w / 2 - 8, h / 2 - 52, ww, wh));

    // body
    [body setFill];
    UIBezierPath *bp = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(-w / 2, -h / 2, w, h) cornerRadius:_carType == 1 ? 26 : 16];
    [bp fill];
    [[UIColor colorWithWhite:0 alpha:0.5] setStroke];
    bp.lineWidth = 2; [bp stroke];

    if (_carType == 2) {
        // truck: cab + open bed
        CGContextSetRGBFillColor(c, 0.1, 0.15, 0.2, 1);
        CGContextFillRect(c, CGRectMake(-w / 2 + 8, -h / 2 + 24, w - 16, 20));      // windshield
        CGContextSetRGBFillColor(c, 0.15, 0.15, 0.15, 1);
        CGContextFillRect(c, CGRectMake(-w / 2 + 8, 6, w - 16, h / 2 - 14));        // bed
    } else {
        CGContextSetRGBFillColor(c, 0.1, 0.15, 0.2, 1);
        CGContextFillRect(c, CGRectMake(-w / 2 + 8, -h / 2 + 30, w - 16, 22));      // windshield
        CGContextFillRect(c, CGRectMake(-w / 2 + 8, h / 2 - 40, w - 16, 16));       // rear window
        [[UIColor colorWithWhite:1 alpha:0.18] setFill];
        CGContextFillRect(c, CGRectMake(-w / 2 + 8, -h / 2 + 52, w - 16, h - 92));  // roof highlight
        if (_carType == 1) {                                                         // racing stripes
            CGContextSetRGBFillColor(c, 1, 1, 1, 0.8);
            CGContextFillRect(c, CGRectMake(-8, -h / 2 + 4, 6, h - 8));
            CGContextFillRect(c, CGRectMake(2, -h / 2 + 4, 6, h - 8));
        }
    }
    // headlights
    CGContextSetRGBFillColor(c, 1, 1, 0.7, 1);
    CGContextFillEllipseInRect(c, CGRectMake(-w / 2 + 4, -h / 2 + 4, 14, 10));
    CGContextFillEllipseInRect(c, CGRectMake(w / 2 - 18, -h / 2 + 4, 14, 10));
    // tail lights (bright when braking)
    CGContextSetRGBFillColor(c, 1, _brake ? 0.1 : 0.0, 0, _brake ? 1 : 0.7);
    CGContextFillRect(c, CGRectMake(-w / 2 + 4, h / 2 - 8, 14, 5));
    CGContextFillRect(c, CGRectMake(w / 2 - 18, h / 2 - 8, 14, 5));

    CGContextRestoreGState(c);
}

- (void)drawText:(NSString *)s at:(CGPoint)p size:(CGFloat)sz color:(UIColor *)col {
    [col set];
    [s drawAtPoint:p withFont:[UIFont boldSystemFontOfSize:sz]];
}

- (void)drawHUD:(CGContextRef)c size:(CGSize)sz {
    // panel
    CGContextSetRGBFillColor(c, 0, 0, 0, 0.55);
    [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(15, 15, 250, 190) cornerRadius:14] fill];

    [self drawText:[NSString stringWithFormat:@"%d", (int)_speed] at:CGPointMake(30, 18) size:64 color:[UIColor whiteColor]];
    [self drawText:@"km/h" at:CGPointMake(175, 52) size:22 color:[UIColor lightGrayColor]];
    [self drawText:[NSString stringWithFormat:@"GEAR %d", _gear] at:CGPointMake(30, 92) size:30 color:[UIColor yellowColor]];

    // rpm bar
    float rpm = MIN(1.2f, _speed / [self gearMax]);
    CGContextSetRGBFillColor(c, 0.3, 0.3, 0.3, 1);
    CGContextFillRect(c, CGRectMake(30, 135, 220, 14));
    if (rpm > 0.85f) CGContextSetRGBFillColor(c, 1, 0.1, 0.1, 1); else CGContextSetRGBFillColor(c, 0.2, 0.9, 0.3, 1);
    CGContextFillRect(c, CGRectMake(30, 135, 220 * MIN(1.0f, rpm), 14));
    [self drawText:@"RPM" at:CGPointMake(30, 152) size:14 color:[UIColor lightGrayColor]];
    [self drawText:[NSString stringWithFormat:@"%.2f km", _distance / 1000.0f] at:CGPointMake(120, 152) size:20 color:[UIColor whiteColor]];

    // info under top-right buttons
    NSString *info = [NSString stringWithFormat:@"%@ · %@", _carNames[_carType], _colorNames[_colorIdx]];
    [self drawText:info at:CGPointMake(sz.width - 300, 100) size:20 color:[UIColor whiteColor]];

    // steering wheel (bottom center-left)
    CGPoint wc = CGPointMake(sz.width / 2 - 260 + 0, sz.height - 90);
    wc = CGPointMake(sz.width - sz.width + 400, sz.height - 85);
    CGContextSaveGState(c);
    CGContextTranslateCTM(c, wc.x, wc.y);
    CGContextRotateCTM(c, _steer * 1.0f);
    CGContextSetRGBStrokeColor(c, 0.9, 0.9, 0.9, 0.9);
    CGContextSetLineWidth(c, 9);
    CGContextStrokeEllipseInRect(c, CGRectMake(-45, -45, 90, 90));
    CGContextSetLineWidth(c, 7);
    CGContextMoveToPoint(c, -45, 0); CGContextAddLineToPoint(c, 45, 0);
    CGContextMoveToPoint(c, 0, 0); CGContextAddLineToPoint(c, 0, 45);
    CGContextStrokePath(c);
    CGContextSetRGBFillColor(c, 1, 0.2, 0.2, 1);
    CGContextFillRect(c, CGRectMake(-5, -48, 10, 14));  // top marker
    CGContextRestoreGState(c);
}

- (void)removeFromSuperview { [_link invalidate]; [super removeFromSuperview]; }

@end
