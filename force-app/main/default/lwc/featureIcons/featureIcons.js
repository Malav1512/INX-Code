import healthIcon from '@salesforce/resourceUrl/health';
import ixmTimeIcon from '@salesforce/resourceUrl/ixmTime';
import convertIcon from '@salesforce/resourceUrl/convert';
import linkIcon from '@salesforce/resourceUrl/link';
import faqsIcon from '@salesforce/resourceUrl/faqs';
import generalIcon from '@salesforce/resourceUrl/general';
import reportIcon from '@salesforce/resourceUrl/report';
import translateIcon from '@salesforce/resourceUrl/translate';
import smartCardIcon from '@salesforce/resourceUrl/smartCard';
import syncIcon from '@salesforce/resourceUrl/sync';
import toolsIcon from '@salesforce/resourceUrl/tools';
import logsIcon from '@salesforce/resourceUrl/logs';
import devicesIcon from '@salesforce/resourceUrl/devices';
import userIcon from '@salesforce/resourceUrl/user';
import configIcon from '@salesforce/resourceUrl/config';

import kbFeatureIcon from '@salesforce/resourceUrl/kb_feature_icon';
import kbVideoIcon from '@salesforce/resourceUrl/kb_video_icon';
import kbFaqIcon from '@salesforce/resourceUrl/kb_faq_icon';
import kbDownloadIcon from '@salesforce/resourceUrl/kb_download_icon';
import kbPolicyIcon from '@salesforce/resourceUrl/kb_policy_icon';
import kbManualIcon from '@salesforce/resourceUrl/kb_manual_icon';

const FEATURE_ICON_LIBRARY = [
    { key: 'health', label: 'Health', url: healthIcon, aliases: ['health'] },
    { key: 'ixmTime', label: 'IXM Time', url: ixmTimeIcon, aliases: ['ixm time', 'ixmtime', 'time'] },
    { key: 'convert', label: 'Convert', url: convertIcon, aliases: ['convert', 'conversion'] },
    { key: 'link', label: 'Link', url: linkIcon, aliases: ['link', 'links'] },
    { key: 'faqs', label: 'FAQs', url: faqsIcon, aliases: ['faq', 'faqs'] },
    { key: 'general', label: 'General', url: generalIcon, aliases: ['general', 'default', 'misc', 'other'] },
    { key: 'report', label: 'Report', url: reportIcon, aliases: ['report', 'reports'] },
    { key: 'translate', label: 'Translate', url: translateIcon, aliases: ['translate', 'translation', 'language'] },
    { key: 'smartCard', label: 'Smart Card', url: smartCardIcon, aliases: ['smart card', 'smartcard'] },
    { key: 'sync', label: 'Sync', url: syncIcon, aliases: ['sync', 'synchronize', 'synchronization'] },
    { key: 'tools', label: 'Tools', url: toolsIcon, aliases: ['tool', 'tools'] },
    { key: 'logs', label: 'Logs', url: logsIcon, aliases: ['log', 'logs'] },
    { key: 'devices', label: 'Devices', url: devicesIcon, aliases: ['device', 'devices'] },
    { key: 'user', label: 'User', url: userIcon, aliases: ['user', 'users'] },
    { key: 'config', label: 'Config', url: configIcon, aliases: ['config', 'configuration', 'settings'] },
    { key: 'kb_feature', label: 'Feature Description (KB)', url: kbFeatureIcon, aliases: ['kb_feature', 'kb_feature_icon', 'utility:description'] },
    { key: 'kb_video', label: 'Video (KB)', url: kbVideoIcon, aliases: ['kb_video', 'kb_video_icon', 'utility:video'] },
    { key: 'kb_faq', label: 'FAQ (KB)', url: kbFaqIcon, aliases: ['kb_faq', 'kb_faq_icon', 'utility:question'] },
    { key: 'kb_download', label: 'Download (KB)', url: kbDownloadIcon, aliases: ['kb_download', 'kb_download_icon', 'utility:download'] },
    { key: 'kb_policy', label: 'Policy Shield (KB)', url: kbPolicyIcon, aliases: ['kb_policy', 'kb_policy_icon', 'utility:shield'] },
    { key: 'kb_manual', label: 'User Manual (KB)', url: kbManualIcon, aliases: ['kb_manual', 'kb_manual_icon', 'utility:notebook'] }
];

const FEATURE_ICON_BY_KEY = FEATURE_ICON_LIBRARY.reduce((map, icon) => {
    map[icon.key] = icon;
    return map;
}, {});

const FEATURE_ICON_ALIAS_TO_KEY = FEATURE_ICON_LIBRARY.reduce((map, icon) => {
    map[icon.key.toLowerCase()] = icon.key;
    icon.aliases.forEach(alias => {
        map[alias.toLowerCase()] = icon.key;
    });
    return map;
}, {});

export const FEATURE_ICON_OPTIONS = FEATURE_ICON_LIBRARY.map(icon => ({
    label: icon.label,
    value: icon.key
}));

export const FEATURE_ICON_URLS = FEATURE_ICON_LIBRARY.reduce((map, icon) => {
    map[icon.key] = icon.url;
    return map;
}, {});

function normalizeIconText(value) {
    return (value || '').toString().trim().toLowerCase();
}

function resolveMatchedIconKey(articleOrValue) {
    if (!articleOrValue) {
        return null;
    }

    if (typeof articleOrValue === 'string') {
        const directKey = normalizeIconText(articleOrValue);
        return FEATURE_ICON_ALIAS_TO_KEY[directKey] || (FEATURE_ICON_BY_KEY[articleOrValue] ? articleOrValue : null);
    }

    const explicitValue = normalizeIconText(articleOrValue.Icon__c);
    if (explicitValue && FEATURE_ICON_BY_KEY[articleOrValue.Icon__c]) {
        return articleOrValue.Icon__c;
    }
    if (explicitValue && FEATURE_ICON_ALIAS_TO_KEY[explicitValue]) {
        return FEATURE_ICON_ALIAS_TO_KEY[explicitValue];
    }

    const titleValue = normalizeIconText(articleOrValue.Title__c);
    if (titleValue && FEATURE_ICON_ALIAS_TO_KEY[titleValue]) {
        return FEATURE_ICON_ALIAS_TO_KEY[titleValue];
    }

    const itemTypeValue = normalizeIconText(articleOrValue.Item_Type__c);
    if (itemTypeValue && FEATURE_ICON_ALIAS_TO_KEY[itemTypeValue]) {
        return FEATURE_ICON_ALIAS_TO_KEY[itemTypeValue];
    }

    return null;
}

export function resolveFeatureIconKey(articleOrValue) {
    let iconValue = '';
    if (articleOrValue && typeof articleOrValue === 'object') {
        iconValue = articleOrValue.Icon__c;
    } else if (typeof articleOrValue === 'string') {
        iconValue = articleOrValue;
    }

    if (iconValue && (iconValue.startsWith('http') || iconValue.startsWith('/') || iconValue.startsWith('data:'))) {
        return 'custom';
    }

    return resolveMatchedIconKey(articleOrValue) || 'general';
}

export function resolveFeatureIconUrl(articleOrValue) {
    let iconValue = '';
    if (articleOrValue && typeof articleOrValue === 'object') {
        iconValue = articleOrValue.Icon__c;
    } else if (typeof articleOrValue === 'string') {
        iconValue = articleOrValue;
    }

    if (iconValue && (iconValue.startsWith('http') || iconValue.startsWith('/') || iconValue.startsWith('data:'))) {
        return iconValue;
    }

    const matchedKey = resolveMatchedIconKey(articleOrValue);
    if (matchedKey && FEATURE_ICON_URLS[matchedKey]) {
        return FEATURE_ICON_URLS[matchedKey];
    }

    if (articleOrValue && typeof articleOrValue === 'object' && articleOrValue.Thumbnail_URL__c) {
        return articleOrValue.Thumbnail_URL__c;
    }

    return FEATURE_ICON_URLS.general;
}

export function resolveFeatureIconLabel(articleOrValue) {
    let iconValue = '';
    if (articleOrValue && typeof articleOrValue === 'object') {
        iconValue = articleOrValue.Icon__c;
    } else if (typeof articleOrValue === 'string') {
        iconValue = articleOrValue;
    }

    if (iconValue && (iconValue.startsWith('http') || iconValue.startsWith('/') || iconValue.startsWith('data:'))) {
        return 'Custom Uploaded Icon';
    }

    const key = resolveFeatureIconKey(articleOrValue);
    return FEATURE_ICON_BY_KEY[key] ? FEATURE_ICON_BY_KEY[key].label : FEATURE_ICON_BY_KEY.general.label;
}