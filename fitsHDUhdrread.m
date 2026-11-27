function [hdr, hdrcards] = fitsHDUhdrread(fptr)
% [hdr, hdrcards] = fitsHDUhdrread(fptr)
%   Read the header of Fits HDU into a struct format.
%   The header struct hdr stores only keywords with values. COMMENT and HISTORY
%   keywords are ignored. CONTINUE keywords are properly concatenated. Then each
%   keyword is stored to a field named by its keyword name.
% 
%   Values are converted to MATLAB style formats:
%     
%     + Wrapping single quotes (') are stripped.
%     + Empty values ("'  '") are filled with "".
%     + Null values are filled with strings(0).
%     + Undefined values are filled with [] (empty double)
%     + "T" and "F" are replaced with true and false.
%     + Any other values that are not wrapped with single quotes will be
%       converted to double if they can otherwise left as a string.
%
%   hdrcards is a string array of raw header cards with white trailing spaces
%   stripped. This is returned mostly for debugging purpose. Note that a header
%   card means a single line of raw text of the header. 
%
% INPUTS
% ------
% fptr: file pointer, output of fits.openFile
%   this pointer must be moved to the HDU you want to read by fits.
%
% OUTPUTS
% -------
% hdr: struct
%   Header of fit HDU as a struct.
% 
% hdrcards: string array
%   Raw header cards with white trailing spaces stripped. The shape is (n x 1)
%   where n is the number of cards except for END. 
%   

import matlab.io.*;
% Read Hdr
n = fits.getHdrSpace(fptr);
hdrcards = strings(n, 1);

for j = 1:n
    hdrcards{j, 1} = fits.readRecord(fptr, j);
end

keynames = strip(hdrcards.extractBefore(min(8, strlength(hdrcards)) + 1), ...
    "right", " ");

data_rows = ~any(keynames == ["", "COMMENT", "HISTORY"], 2);

hdrcards_key = hdrcards(data_rows);
keynames_key = keynames(data_rows);

valcoms = extractAfter(hdrcards_key, 10);
vc_ptrn = "\s*(?<value>('.*'|[^/]*?[^/\s]*))\s*[/]{0,1}\s*(?<comment>.*)?\s*";
mtch = regexp(valcoms, vc_ptrn, 'names');

nRow = numel(hdrcards_key);
i=1;
hdr = struct();
while i <= nRow
    keyname = keynames_key(i);
    val = mtch{i}.value;
    if ~isempty(val)
        if val == ""
            % UNDEFINED (value is blank)
            % KEYWORD =     / undefined keyword
            % []
            val = [];
        elseif val == "''"
            % NULL (value is empty string)
            % KEYWORD = ''  / null string keyword
            % strings(0)
            val = strings(0);
        elseif ~isempty(regexp(val, "^'\s+'$", "ONCE"))
            % Empty " " (value is string of white space(s))
            % KEYWORD = ' ' / empty string keyword
            % ""
            val = "";
        elseif val == "T"
            val = true;
        elseif val == "F"
            val = false;
        elseif startsWith(val, "'") && endsWith(val, "'")
            val = extractBetween(val, 2, strlength(val)-1); % strip "'"
            while endsWith(val, "&") && i < nRow ...
                    && keynames_key(i+1) == "CONTINUE"
                i = i + 1;
                valcont = mtch{i}.value;
                if startsWith(valcont, "'") && endsWith(valcont, "'")
                    valcont = extractBetween(valcont, 2, strlength(valcont)-1);
                end
                val = extractBefore(val, strlength(val)) + valcont;
            end
            val = strip(val);
        else
            value_dbl = str2double(val);
            if ~isnan(value_dbl), val = value_dbl; end
        end
        hdr.(keyname) = val;
    end
    i = i + 1;
end

end
