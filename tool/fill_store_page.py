"""Fill in the App Store page from docs/app-store-texts.md. Never sends anything to review.

Usage: fill_store_page.py KEY.p8 look|version|pictures|answers|coffee
  look      shows what Apple has and changes nothing
  version   the version number, build, texts, links, categories, price, countries and reviewer notes
  answers   the age rating and third-party content, the same answers as for Daily Bible 4u
  pictures  the App Store pictures in docs/store
  coffee    the review picture of the "Buy me a coffee" purchase
Environment: ASC_KEY_ID, ASC_ISSUER_ID, BUNDLE_ID and, for version, VERSION and BUILD.
The log is public, so the contact person for App Review is never printed.
"""
import hashlib
import json
import os
import re
import sys
import time
import urllib.error
import urllib.request
from pathlib import Path

from check_apple_key import stop, token

ROOT = 'https://api.appstoreconnect.apple.com'
SITE = 'https://neehararora.github.io/daily-gita-4u/'
SISTER = 'com.dailybible4u.app'  # the owner's first app, for the review contact and the copyright line
STORE = Path(__file__).parent.parent / 'docs/store'
KEY = sys.argv[1]


def call(method, path, body=None, allow=()):
    """Apple's answer, or None for an error code listed in allow."""
    pass_ = token(KEY, os.environ['ASC_KEY_ID'].strip(), os.environ['ASC_ISSUER_ID'].strip())
    request = urllib.request.Request(
        ROOT + path,
        method=method,
        data=json.dumps(body).encode() if body else None,
        headers={'Authorization': f'Bearer {pass_}', 'Content-Type': 'application/json'},
    )
    try:
        text = urllib.request.urlopen(request, timeout=60).read()
        return json.loads(text) if text else {}
    except urllib.error.HTTPError as error:
        if error.code in allow:
            return None
        notes = json.loads(error.read() or b'{}').get('errors', [])
        stop(f'{method} {path}: {error.code} ' + '; '.join(str(n.get('detail')) for n in notes))


def get(path, **kwargs):
    answer = call('GET', path, **kwargs)
    return answer and answer.get('data')


def change(kind, id_, attributes=None, relationships=None):
    data = {'type': kind, 'id': id_}
    if attributes:
        data['attributes'] = attributes
    if relationships:
        data['relationships'] = relationships
    return call('PATCH', f'/v1/{kind}/{id_}', {'data': data})


def link(kind, id_):
    return {'data': {'type': kind, 'id': id_}}


def create(kind, attributes=None, relationships=None, version='v1', included=None):
    data = {'type': kind}
    if attributes:
        data['attributes'] = attributes
    if relationships:
        data['relationships'] = relationships
    body = {'data': data}
    if included:
        body['included'] = included
    return call('POST', f'/{version}/{kind}', body)['data']


def texts():
    page = Path(__file__).parent.parent.joinpath('docs/app-store-texts.md').read_text()
    parts = re.finditer(r'^## (.+?)\n(.*?)(?=^## |\Z)', page, re.S | re.M)
    return {p[1].split(' (')[0]: p[2].strip() for p in parts}


def find():
    app = get(f"/v1/apps?filter[bundleId]={os.environ['BUNDLE_ID']}")[0]
    version = get(f"/v1/apps/{app['id']}/appStoreVersions?limit=1")[0]
    infos = get(f"/v1/apps/{app['id']}/appInfos")
    info = next((i for i in infos if i['attributes']['state'] != 'READY_FOR_DISTRIBUTION'), infos[0])  # the one that can be changed
    return app, version, info


def look():
    app, version, info = find()
    a = app['attributes']
    print('APP', a['name'], a['primaryLocale'], 'third-party content:', a.get('contentRightsDeclaration'))
    v = version['attributes']
    print('VERSION', v['versionString'], v.get('appVersionState'), v.get('releaseType'), 'copyright:', bool(v.get('copyright')))
    build = get(f"/v1/appStoreVersions/{version['id']}/build", allow=(404,))
    print('  build:', build and build['attributes']['version'])
    for t in get(f"/v1/appStoreVersions/{version['id']}/appStoreVersionLocalizations"):
        x = t['attributes']
        print('  texts', x['locale'], {k: len(str(w)) if w else None for k, w in x.items() if k != 'locale'})
        for s in get(f"/v1/appStoreVersionLocalizations/{t['id']}/appScreenshotSets"):
            shots = get(f"/v1/appScreenshotSets/{s['id']}/appScreenshots")
            print('  pictures', s['attributes']['screenshotDisplayType'], [(p['attributes']['fileName'], (p['attributes'].get('assetDeliveryState') or {}).get('state')) for p in shots])
    review = get(f"/v1/appStoreVersions/{version['id']}/appStoreReviewDetail", allow=(404,))
    print('  review details:', review and {k: bool(w) for k, w in review['attributes'].items()})
    print('INFO', info['attributes'].get('state'), info['attributes'].get('appStoreAgeRating'))
    for part in ('primaryCategory', 'secondaryCategory'):
        c = get(f"/v1/appInfos/{info['id']}/{part}", allow=(404,))
        print(' ', part, c and c['id'])
    for t in get(f"/v1/appInfos/{info['id']}/appInfoLocalizations"):
        x = t['attributes']
        print('  texts', x['locale'], x['name'], '|', x['subtitle'], '|', x['privacyPolicyUrl'])
    age = get(f"/v1/appInfos/{info['id']}/ageRatingDeclaration")
    print('  age questions', json.dumps(age['attributes']))
    price = call('GET', f"/v1/apps/{app['id']}/appPriceSchedule?include=manualPrices,baseTerritory", allow=(404,))
    print('PRICE set:', bool(price and price.get('included')))
    places = get(f"/v1/apps/{app['id']}/appAvailabilityV2", allow=(404,))
    if places:
        rows = get(f"/v2/appAvailabilities/{places['id']}/territoryAvailabilities?limit=200&include=territory")
        off = [r['relationships']['territory']['data']['id'] for r in rows if not r['attributes']['available']]
        print('COUNTRIES', len(rows) - len(off), 'without', off)
    else:
        print('COUNTRIES not set')
    builds = get(f"/v1/builds?filter[app]={app['id']}&sort=-uploadedDate&limit=4")
    print('BUILDS', [(b['attributes']['version'], b['attributes']['processingState']) for b in builds])
    look_coffee(app)


def fill_version():
    app, version, info = find()
    if version['attributes']['appVersionState'] != 'PREPARE_FOR_SUBMISSION':
        stop('This version cannot be changed now: ' + version['attributes']['appVersionState'])
    say = texts()

    build = get(f"/v1/builds?filter[app]={app['id']}&filter[version]={os.environ['BUILD']}")[0]
    if build['attributes']['processingState'] != 'VALID':
        stop('Apple has not finished with this build.')
    sister = get(f'/v1/apps?filter[bundleId]={SISTER}')[0]
    sister = get(f"/v1/apps/{sister['id']}/appStoreVersions?limit=1")[0]
    change('appStoreVersions', version['id'], {
        'versionString': os.environ['VERSION'], 'releaseType': 'AFTER_APPROVAL', 'copyright': sister['attributes']['copyright'],
    }, {'build': link('builds', build['id'])})

    page = get(f"/v1/appStoreVersions/{version['id']}/appStoreVersionLocalizations")[0]
    change('appStoreVersionLocalizations', page['id'], {
        'description': say['Description'],
        'keywords': say['Keywords'],
        'promotionalText': say['Promotional text'],
        'supportUrl': SITE,
    })
    page = get(f"/v1/appInfos/{info['id']}/appInfoLocalizations")[0]
    change('appInfoLocalizations', page['id'], {'subtitle': say['Subtitle'], 'privacyPolicyUrl': SITE + 'privacy.html'})
    change('appInfos', info['id'], relationships={
        'primaryCategory': link('appCategories', 'REFERENCE'),
        'secondaryCategory': link('appCategories', 'LIFESTYLE'),
    })

    notes = {'notes': say['Notes for the reviewer'], 'demoAccountRequired': False}
    person = get(f"/v1/appStoreVersions/{sister['id']}/appStoreReviewDetail")['attributes']
    notes |= {k: person[k] for k in ('contactFirstName', 'contactLastName', 'contactPhone', 'contactEmail')}
    review = get(f"/v1/appStoreVersions/{version['id']}/appStoreReviewDetail", allow=(404,))
    if review:
        change('appStoreReviewDetails', review['id'], notes)
    else:
        create('appStoreReviewDetails', notes, {'appStoreVersion': link('appStoreVersions', version['id'])})

    price = call('GET', f"/v1/apps/{app['id']}/appPriceSchedule?include=manualPrices", allow=(404,))
    if not (price and price.get('included')):
        points = get(f"/v1/apps/{app['id']}/appPricePoints?filter[territory]=USA&limit=200")
        free = next(p for p in points if float(p['attributes']['customerPrice']) == 0)
        create('appPriceSchedules', None, {
            'app': link('apps', app['id']),
            'baseTerritory': link('territories', 'USA'),
            'manualPrices': {'data': [{'type': 'appPrices', 'id': '${free}'}]},
        }, included=[{
            'type': 'appPrices', 'id': '${free}', 'attributes': {'startDate': None},
            'relationships': {'appPricePoint': link('appPricePoints', free['id'])},
        }])

    if not get(f"/v1/apps/{app['id']}/appAvailabilityV2", allow=(404,)):
        places = [t['id'] for t in get('/v1/territories?limit=200')]
        create('appAvailabilities', {'availableInNewTerritories': False}, {
            'app': link('apps', app['id']),
            'territoryAvailabilities': {'data': [{'type': 'territoryAvailabilities', 'id': '${%s}' % t} for t in places]},
        }, version='v2', included=[{
            'type': 'territoryAvailabilities', 'id': '${%s}' % t,
            'attributes': {'available': t != 'CHN'},
            'relationships': {'territory': link('territories', t)},
        } for t in places])


def fill_answers():
    """The same answers as for Daily Bible 4u."""
    app, _, info = find()
    change('apps', app['id'], {'contentRightsDeclaration': 'USES_THIRD_PARTY_CONTENT'})
    age = get(f"/v1/appInfos/{info['id']}/ageRatingDeclaration")
    no = ('advertising', 'gambling', 'lootBox', 'messagingAndChat', 'parentalControls', 'ageAssurance', 'sharedLocation',
          'datingAndRelationships', 'socialMedia', 'unrestrictedWebAccess', 'userGeneratedContent', 'healthOrWellnessTopics')
    none = ('contests', 'gamblingSimulated', 'medicalOrTreatmentInformation', 'profanityOrCrudeHumor', 'sexualContentOrNudity',
            'sexualContentGraphicAndNudity', 'violenceCartoonOrFantasy', 'violenceRealisticProlongedGraphicOrSadistic')
    # The Gita is set on a battlefield, and its text mentions these.
    some = ('violenceRealistic', 'matureOrSuggestiveThemes', 'horrorOrFearThemes',
            'alcoholTobaccoOrDrugUseOrReferences', 'gunsOrOtherWeapons')
    change('ageRatingDeclarations', age['id'], {
        **{k: False for k in no}, **{k: 'NONE' for k in none}, **{k: 'INFREQUENT' for k in some},
    })


def fill_coffee():
    """The picture that App Review wants to see. The rest of the purchase is filled in already."""
    app, _, _ = find()
    id_ = find_coffee(app)['id']
    old = get(f'/v2/inAppPurchases/{id_}/appStoreReviewScreenshot', allow=(404,))
    if old:
        call('DELETE', f"/v1/inAppPurchaseAppStoreReviewScreenshots/{old['id']}")
    upload('inAppPurchaseAppStoreReviewScreenshots', STORE / 'review-coffee.jpg', {'inAppPurchaseV2': link('inAppPurchases', id_)})
    time.sleep(60)  # Apple checks the picture before it shows it as complete.


def find_coffee(app):
    rows = get(f"/v1/apps/{app['id']}/inAppPurchasesV2?limit=200")
    return next((r for r in rows if r['attributes']['productId'] == 'gita_coffee'), None)


def coffee_price(id_):
    """The US prices that are set by hand."""
    plan = call('GET', f'/v2/inAppPurchases/{id_}/iapPriceSchedule', allow=(404,))
    if not (plan and plan.get('data')):
        return []
    prices = call('GET', f"/v1/inAppPurchasePriceSchedules/{plan['data']['id']}/manualPrices"
                  '?include=inAppPurchasePricePoint,territory', allow=(404,)) or {}
    return [x['attributes']['customerPrice'] for x in prices.get('included', []) if x['type'] == 'inAppPurchasePricePoints']


def look_coffee(app):
    coffee = find_coffee(app)
    if not coffee:
        return print('COFFEE not made yet')
    c, id_ = coffee['attributes'], coffee['id']
    print('COFFEE', id_, c['productId'], c['name'], c['inAppPurchaseType'], c['state'], 'review note:', bool(c.get('reviewNote')))
    for t in get(f'/v2/inAppPurchases/{id_}/inAppPurchaseLocalizations'):
        print('COFFEE texts', t['attributes']['locale'], t['attributes']['name'], '|', t['attributes']['description'])
    shot = get(f'/v2/inAppPurchases/{id_}/appStoreReviewScreenshot', allow=(404,))
    print('COFFEE picture', shot and (shot['attributes']['fileName'], (shot['attributes'].get('assetDeliveryState') or {}).get('state')))
    print('COFFEE US price', coffee_price(id_))
    places = get(f'/v2/inAppPurchases/{id_}/inAppPurchaseAvailability', allow=(404,))
    rows = places and get(f"/v1/inAppPurchaseAvailabilities/{places['id']}/availableTerritories?limit=200")
    print('COFFEE countries', rows and len(rows), 'China:', rows and any(r['id'] == 'CHN' for r in rows))


def upload(kind, file, relationships):
    """Reserve a place for the picture, send its parts and tell Apple that it is complete."""
    data = file.read_bytes()
    place = create(kind, {'fileName': file.name, 'fileSize': len(data)}, relationships)
    for part in place['attributes']['uploadOperations']:
        start = part['offset']
        urllib.request.urlopen(urllib.request.Request(
            part['url'], method=part['method'], data=data[start:start + part['length']],
            headers={h['name']: h['value'] for h in part['requestHeaders']},
        ), timeout=120).read()
    change(kind, place['id'], {'uploaded': True, 'sourceFileChecksum': hashlib.md5(data).hexdigest()})


def fill_pictures():
    _, version, _ = find()
    page = get(f"/v1/appStoreVersions/{version['id']}/appStoreVersionLocalizations")[0]
    sets = get(f"/v1/appStoreVersionLocalizations/{page['id']}/appScreenshotSets")
    kind = 'APP_IPHONE_67'  # Apple's name for the largest iPhone, 6.9 inches included.
    place = next((s for s in sets if s['attributes']['screenshotDisplayType'] == kind), None) or create(
        'appScreenshotSets', {'screenshotDisplayType': kind}, {'appStoreVersionLocalization': link('appStoreVersionLocalizations', page['id'])}
    )
    for old in get(f"/v1/appScreenshotSets/{place['id']}/appScreenshots"):
        call('DELETE', f"/v1/appScreenshots/{old['id']}")
    for file in sorted(STORE.glob('[0-9]-*.jpg')):
        upload('appScreenshots', file, {'appScreenshotSet': link('appScreenshotSets', place['id'])})
    time.sleep(60)  # Apple checks the pictures before it shows them as complete.


if __name__ == '__main__':
    {'look': lambda: None, 'version': fill_version, 'pictures': fill_pictures, 'answers': fill_answers, 'coffee': fill_coffee}[sys.argv[2]]()
    look()
